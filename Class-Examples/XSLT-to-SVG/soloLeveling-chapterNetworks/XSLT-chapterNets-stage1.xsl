<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
    xmlns:xs="http://www.w3.org/2001/XMLSchema"
    xmlns:math="http://www.w3.org/2005/xpath-functions/math"
    exclude-result-prefixes="xs math"
    version="3.0">
    <!-- 2026-12-01 ebb: I'm trying a little experiment to output an SVG "network cluster"
        of characters appearing together in each manhwa chapter. 
        Circular nodes, sized based on number of appearances in the chapter. 
        Connector lines "weighted" (thickened) based on counts of appearances together on same page?
    -->
  
    <xsl:output method="html" indent="yes"/>
   
    <xsl:variable name="chapters" as="document-node()+" select="collection('chapter_xml?select=*.xml')"/>
    
    <xsl:template match="/">
        <html>
            <head>
                <title>Data</title>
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
                    </ul>
                </nav>
                <div class="container">
                   <h1>Who appears together in each chapter?</h1>

          <xsl:for-each select="$chapters">
              <xsl:variable name="currentChapter" as="document-node()" select="current()"/>
              <xsl:variable name="characters" as="xs:string+" 
                  select="current()//@who ! normalize-space() => distinct-values()"/>
              <xsl:variable name="characterCount" as="xs:integer" select="$characters => count()"/>
            <div class="chapterData">
                <section class="summaryChart">
                    <p>Number of characters in this chapter: <xsl:value-of select="$characterCount"/> </p>
                   <table>
                       <tr><th>Character</th>
                           <th>Number of <code>@who</code> appearances</th>
                       </tr>
                       <xsl:for-each select="$characters">
                           <xsl:sort select="$currentChapter//*
                               [@who ! normalize-space() = current()] => count()" 
                               order="descending"/>
                           <tr>
                               <td><xsl:value-of select="current()"/></td>
                               <td><xsl:value-of 
                                    select="$currentChapter//*
                                    [@who ! normalize-space() = current()] => count()"/></td>
                           </tr>
                       </xsl:for-each>
                       
                   </table>
                </section>
               <figure class="svg">
    
                <svg xmlns="http://www.w3.org/2000/svg"
                    width="900"
                    height="650"
                    viewBox="0 0 900 650">
                    <xsl:for-each select="$characters">
                      
                    </xsl:for-each>
          
                </svg>
               </figure>
            </div>
          </xsl:for-each>
                </div>
            </body>
        </html>
    </xsl:template>
    
</xsl:stylesheet>

