<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:math="http://www.w3.org/2005/xpath-functions/math"
    xmlns:ebb="http://newtfire.org/ebb/functions"
    exclude-result-prefixes="xs math ebb"
    version="3.0">
    <!-- 2026-12-01 ebb: I'm trying a little experiment to output an SVG "network cluster"
        of characters appearing together in each manhwa chapter.
        Circular nodes, sized based on number of appearances in the chapter.
        Connector lines "weighted" (thickened) based on counts of appearances together on same page?
        STAGE 2: the SVG is built by the XSLT function ebb:chapterNetwork(), called next to the table.
        To introduce our own XSLT functions, we need to put them in a namespace,
        and you can totally make these up. Typically, namespaces take the form of URLs like this. 
    -->

    <xsl:output method="html" html-version="5" indent="yes"/>

    <xsl:variable name="chapters" as="document-node()+" select="collection('chapter_xml?select=*.xml')"/>

    <!-- ===== Drawing constants ===== -->
    <xsl:variable name="maxR" as="xs:double" select="40"/>
    <xsl:variable name="minR" as="xs:double" select="8"/>
    <xsl:variable name="gap" as="xs:double" select="30"/>
    <xsl:variable name="minRing" as="xs:double" select="120"/>
    <xsl:variable name="labelRoom" as="xs:double" select="150"/>
    <xsl:variable name="maxStroke" as="xs:double" select="12"/>

    <!-- ===== FUNCTIONS ===== -->

    <!-- The one place that decides when two @who values are "the same character".
         Upper-case + normalize-space now; later you could add a lookup map here
         (e.g. SONG CHI-YEOL → SONG CHI-YUL) and everything else follows. -->
    <xsl:function name="ebb:charKey" as="xs:string">
        <xsl:param name="who" as="xs:string"/>
        <xsl:sequence select="$who => normalize-space() => upper-case()"/>
    </xsl:function>

    <!-- One <speaker> per de-duplicated character, most frequent first.
         @name = the most common spelling in the chapter (for display);
         @key  = the upper-cased match key; @count = appearances.
         Computed ONCE per chapter and shared by the table and the SVG. -->
    <xsl:function name="ebb:speakers" as="element(speaker)*">
        <xsl:param name="chapter" as="document-node()"/>
        <xsl:for-each-group select="$chapter//@who" group-by="ebb:charKey(.)">
            <xsl:sort select="count(current-group())" order="descending"/>
            <xsl:variable name="bestSpelling" as="xs:string">
                <xsl:for-each-group select="current-group()" group-by="normalize-space(.)">
                    <xsl:sort select="count(current-group())" order="descending"/>
                    <xsl:if test="position() eq 1"><xsl:sequence select="current-grouping-key()"/></xsl:if>
                </xsl:for-each-group>
            </xsl:variable>
            <speaker name="{$bestSpelling}"
                key="{current-grouping-key()}"
                count="{count(current-group())}"/>
        </xsl:for-each-group>
    </xsl:function>

    <!-- How many pages have both characters on them?
         ↓↓ Swap in your own page element / co-occurrence XPath here. ↓↓ -->
    <xsl:function name="ebb:pagesTogether" as="xs:integer">
        <xsl:param name="chapter" as="document-node()"/>
        <xsl:param name="keyA" as="xs:string"/>
        <xsl:param name="keyB" as="xs:string"/>
        <xsl:sequence select="count($chapter//page
            [.//@who ! ebb:charKey(.) = $keyA]
            [.//@who ! ebb:charKey(.) = $keyB])"/>
    </xsl:function>

    <!-- An XSLT function: (ebb: We use this b/c it's kind of too complicated to set in the template itself.)
        Builds the whole <svg> for one chapter. -->
    <xsl:function name="ebb:chapterNetwork" as="element()">
        <xsl:param name="chapter" as="document-node()"/>
        <xsl:param name="speakers" as="element(speaker)*"/>

        <xsl:variable name="n" as="xs:integer" select="count($speakers)"/>
        <xsl:variable name="maxCount" as="xs:double" select="max($speakers/@count ! xs:double(.))"/>

        <!-- polygon radius: adjacent vertices are 2·R·sin(π/n) apart; make that ≥ 2·maxR + gap -->
        <xsl:variable name="ringR" as="xs:double" select="
            if ($n le 1) then 0
            else max((($maxR * 2 + $gap) div (2 * math:sin(math:pi() div $n)), $minRing))"/>

        <!-- vertex i (0-based) at θ = -π/2 + 2π·i/n, starting at 12 o'clock, going clockwise -->
        <xsl:variable name="nodes" as="element(node)*">
            <xsl:for-each select="$speakers">
                <xsl:variable name="theta" select="-math:pi() div 2 + 2 * math:pi() * (position() - 1) div $n"/>
                <node name="{@name}" key="{@key}" count="{@count}" theta="{$theta}"
                    r="{round(max(($minR, $maxR * math:sqrt(xs:double(@count) div $maxCount))), 2)}"
                    x="{round($ringR * math:cos($theta), 2)}" y="{round($ringR * math:sin($theta), 2)}"/>
            </xsl:for-each>
        </xsl:variable>

        <!-- each unordered pair once; keep only pairs that share at least one page -->
        <xsl:variable name="edges" as="element(edge)*">
            <xsl:for-each select="$nodes">
                <xsl:variable name="a" select="."/>
                <xsl:variable name="aPos" select="position()"/>
                <xsl:for-each select="$nodes[position() gt $aPos]">
                    <xsl:variable name="weight" select="ebb:pagesTogether($chapter, $a/@key, @key)"/>
                    <xsl:if test="$weight gt 0">
                        <edge a="{$a/@name}" b="{@name}" weight="{$weight}"
                            x1="{$a/@x}" y1="{$a/@y}" x2="{@x}" y2="{@y}"/>
                    </xsl:if>
                </xsl:for-each>
            </xsl:for-each>
        </xsl:variable>
        <xsl:variable name="maxWeight" as="xs:double" select="(max($edges/@weight ! xs:double(.)), 1)[1]"/>

        <xsl:variable name="half" select="round($ringR + $maxR + $labelRoom)"/>

        <!-- viewBox centered on 0,0; width 100% lets CSS size it inside its container -->
        <svg xmlns="http://www.w3.org/2000/svg"
            viewBox="{-$half} {-$half} {2 * $half} {2 * $half}"
            width="100%" font-family="sans-serif">
            <!-- edges first, so circles paint over the line ends -->
            <g stroke="#7a8fa6" stroke-linecap="round">
                <xsl:for-each select="$edges">
                    <xsl:variable name="w" select="xs:double(@weight)"/>
                    <line x1="{@x1}" y1="{@y1}" x2="{@x2}" y2="{@y2}"
                        stroke-width="{round(1 + ($maxStroke - 1) * $w div $maxWeight, 2)}"
                        stroke-opacity="{round(0.25 + 0.6 * $w div $maxWeight, 2)}">
                        <title><xsl:value-of select="@a || ' &amp; ' || @b || ': ' || @weight || ' pages'"/></title>
                    </line>
                </xsl:for-each>
            </g>
            <g>
                <xsl:for-each select="$nodes">
                    <xsl:variable name="theta" select="xs:double(@theta)"/>
                    <xsl:variable name="cos" select="math:cos($theta)"/>
                    <xsl:variable name="push" select="$ringR + xs:double(@r) + 10"/>
                    <circle cx="{@x}" cy="{@y}" r="{@r}" fill="#d9822b" stroke="white" stroke-width="2">
                        <title><xsl:value-of select="@name || ': ' || @count"/></title>
                    </circle>
                    <text font-size="14"
                        x="{if ($n le 1) then 0 else round($push * $cos, 2)}"
                        y="{if ($n le 1) then xs:double(@r) + 22 else round($push * math:sin($theta) + 5, 2)}"
                        text-anchor="{if ($n le 1) then 'middle'
                                      else if ($cos gt 0.2) then 'start'
                                      else if ($cos lt -0.2) then 'end' else 'middle'}">
                        <xsl:value-of select="@name || ' (' || @count || ')'"/>
                    </text>
                </xsl:for-each>
            </g>
        </svg>
    </xsl:function>

    <!-- ===== MAIN TEMPLATE ===== -->
    <xsl:template match="/">
        <html>
            <head>
                <title>Chapter Networks</title>
                <link rel="stylesheet" type="text/css" href="formatWebsite.css" />
                <link rel="icon" href="images/icon.jpg"/>
            </head>

            <body>
                <nav class="navbar">
                    <a href="index.html"><img src="images/SL_HomePic.jpg" alt="This is the image go to home page" width="100" height="50"/></a>
                    <ul class="menu">
                        <li><a href="index.html">Home</a></li>
                        <li><a href="method.html">Method</a></li>
                        <li><a href="chapters.html">Chapters</a></li>
                        <li><a href="data.html">Data</a></li>
                        <li><a href="chapterNetworks.html">Chapter Networks</a></li>
                        <!--ebb: You want to add a new menu item to your navbar if you keep this.  -->
                    </ul>
                </nav>
                <div class="container">
                   <h1>Who appears together in each chapter?</h1>

          <xsl:for-each select="$chapters">
              <xsl:sort select="chapter/@num ! number()"/>
              <!--ebb: I've added the xsl:sort to control the sequence
              of the output. (Watch what happens if you comment it out!) -->
              
              <xsl:variable name="currentChapter" as="document-node()" select="current()"/>
              <xsl:variable name="speakers" as="element(speaker)*" select="ebb:speakers($currentChapter)"/>
            <div class="chapterData">
                <h2>Chapter <xsl:value-of select="chapter/@num"/></h2>
               <div class="svg-flex"> <!--ebb: I'm setting up a flex container here so we can center the h2 
               with the chapter name-->
                    <figure class="svg">
                        <xsl:sequence select="ebb:chapterNetwork($currentChapter, $speakers)"/>
                    </figure>
                    <section class="summaryChart">
                       <p>Number of characters in this chapter: <xsl:value-of select="count($speakers)"/> </p>
                       <table>
                           <tr><th>Character</th>
                               <th>Number of <code>@who</code> appearances</th>
                           </tr>
                           <!-- already sorted by ebb:speakers() -->
                           <xsl:for-each select="$speakers">
                               <tr>
                                   <td><xsl:value-of select="@name"/></td>
                                   <td><xsl:value-of select="@count"/></td>
                               </tr>
                           </xsl:for-each>
                       </table>
                    </section>
               </div>
            </div>
          </xsl:for-each>
                </div>
            </body>
        </html>
    </xsl:template>

</xsl:stylesheet>
