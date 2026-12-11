<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  xmlns:b64="https://github.com/ilyakharlamov/xslt_base64" version="2.0" exclude-result-prefixes="lcg cda fhir xs xsi sdtc xhtml b64">
  <!--***   Date and Time functions and templates  *** -->
  <!-- FUNCTION: to return the timezone offset of a CDA TS as a FHIR offset ('-05:00'), or the
       empty sequence when the TS carries no offset. -->
  <xsl:function name="lcg:tzFromcdaTS" as="xs:string?">
    <xsl:param name="cdaTS" as="xs:string?" />
    <xsl:if test="matches($cdaTS, '[-+][0-9]{4}$')">
      <xsl:sequence select="concat(substring($cdaTS, string-length($cdaTS) - 4, 3), ':', substring($cdaTS, string-length($cdaTS) - 1, 2))" />
    </xsl:if>
  </xsl:function>
  <!-- 20260810 Claude (CDAFHIR-001): the document's timezone, used by lcg:cdaTS2date when a CDA TS
       carries no offset of its own. Three rungs, in order:
         1. ClinicalDocument/effectiveTime's offset - the sending system's own stamp. It is 1..1 in
            CDA and carries an offset in all 34 corpus documents, so this is the rung that fires.
         2. The most common offset elsewhere in the document, ties broken lexically so the result is
            deterministic. NOTE the hazard measured on 20260810: in 'Test eICR (1).xml' the plurality
            is '+0000' (118 of 178 values) while the real zone is '-0800' - plurality is safe here
            ONLY because rung 1 already catches that document. If this rung ever starts firing on
            real input, re-examine it rather than trusting it.
         3. UTC.
       Rejected alternatives, both measured against the 6 affected corpus documents: plurality as
       rung 1 (wrong on Test eICR, above) and nearest-preceding-offset (wrong on all four eICR R3.1
       samples, where one stray substanceAdministration at -0700 would capture nine values whose
       document header says -0500).
       KNOWN CEILING: an offset is not a timezone, so it cannot be extrapolated across a DST
       boundary. The R3.1 samples carry a -0500 (November, EST) header and one value dated July 2000,
       which was really -0400; that one comes out an hour off. Accepted - the alternative was a value
       that is arbitrarily wrong AND differs between a local run and CI.
       Depends on a whole ClinicalDocument being in context, exactly like $gvCurrentIg: an XSpec
       scenario built from a bare fragment resolves this to rung 3, not to rung 1. -->
  <xsl:variable name="gvDocumentTimezone" as="xs:string">
    <xsl:variable name="vHeaderTz" as="xs:string?" select="lcg:tzFromcdaTS((/cda:ClinicalDocument/cda:effectiveTime[not(@nullFlavor)]/@value)[1])" />
    <xsl:choose>
      <xsl:when test="exists($vHeaderTz)">
        <xsl:sequence select="$vHeaderTz" />
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="vAllTz" as="xs:string*" select="for $v in //@value[matches(., '^[0-9]{8,}(\.[0-9]+)?[-+][0-9]{4}$')] return lcg:tzFromcdaTS($v)" />
        <xsl:variable name="vRankedTz" as="xs:string*">
          <xsl:for-each-group select="$vAllTz" group-by=".">
            <xsl:sort select="count(current-group())" order="descending" />
            <xsl:sort select="current-grouping-key()" order="ascending" />
            <xsl:sequence select="current-grouping-key()" />
          </xsl:for-each-group>
        </xsl:variable>
        <xsl:sequence select="($vRankedTz, '+00:00')[1]" />
      </xsl:otherwise>
    </xsl:choose>
  </xsl:variable>
  <!-- FUNCTION:  to return date part of a CDA TS -->
  <xsl:function name="lcg:dateFromcdaTS" as="xs:string">
    <!-- Just get the date part, ignoring any time data -->
    <xsl:param name="cdaTS" as="xs:string" />
    <xsl:variable name="date" as="xs:string">
      <xsl:choose>
        <xsl:when test="string-length($cdaTS) > 6">
          <xsl:value-of select="string-join((substring($cdaTS, 1, 4), substring($cdaTS, 5, 2), substring($cdaTS, 7, 2)), '-')" />
        </xsl:when>
        <xsl:when test="string-length($cdaTS) > 4">
          <xsl:value-of select="string-join((substring($cdaTS, 1, 4), substring($cdaTS, 5, 2)), '-')" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="substring($cdaTS, 1, 4)" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:value-of select="$date" />
  </xsl:function>
  <!-- 20260811 Claude (CDAFHIR-003): a CDA TS rendered as a comparable xs:dateTime, or the empty
       sequence when it cannot be rendered as one. Date-only values are anchored at midnight in the
       document's timezone rather than the machine's, so the result never depends on where it runs. -->
  <xsl:function name="lcg:cdaTScomparable" as="xs:dateTime?">
    <xsl:param name="cdaTS" as="xs:string?" />
    <xsl:variable name="vFhir" as="xs:string?" select="if (normalize-space($cdaTS)) then lcg:cdaTS2date($cdaTS) else ()" />
    <xsl:choose>
      <xsl:when test="empty($vFhir)" />
      <xsl:when test="$vFhir castable as xs:dateTime">
        <xsl:sequence select="xs:dateTime($vFhir)" />
      </xsl:when>
      <xsl:when test="concat($vFhir, 'T00:00:00', $gvDocumentTimezone) castable as xs:dateTime">
        <xsl:sequence select="xs:dateTime(concat($vFhir, 'T00:00:00', $gvDocumentTimezone))" />
      </xsl:when>
    </xsl:choose>
  </xsl:function>
  <!-- 20260811 Claude (CDAFHIR-003): does a period's high fall on or after its low? Six sites used
       to ask this as `cda:high/@value > cda:low/@value`. Both operands are untypedAtomic, so XPath 2.0
       casts them to xs:string and compares LEXICOGRAPHICALLY - which is right only by accident of CDA's
       zero-padded fixed-width format, and wrong as soon as the two ends carry different offsets or
       different precision ('20201110130000+0900' sorts after '20201110120000-0500' but is four hours
       EARLIER). No corpus document trips it: all 136 low/high pairs share an offset and a precision.
       Fixed for shape, and because the next document need not be so tidy.
       An absent low means "no lower bound", so the high is emitted - preserving the old
       `or not(cda:low/@value)` limb. An unusable high is not emitted.
       20261130 Claude (SG decision): a high EQUAL to its low is emitted (was strictly-after). FHIR per-1
       is `start <= end`, so a one-day period at day precision is valid and its end is source data. -->
  <xsl:function name="lcg:highIsNotBeforeLow" as="xs:boolean">
    <xsl:param name="high" as="xs:string?" />
    <xsl:param name="low" as="xs:string?" />
    <xsl:variable name="vHigh" as="xs:dateTime?" select="lcg:cdaTScomparable($high)" />
    <xsl:variable name="vLow" as="xs:dateTime?" select="lcg:cdaTScomparable($low)" />
    <xsl:sequence select="if (empty($vLow)) then true() else if (empty($vHigh)) then false() else ($vHigh ge $vLow)" />
  </xsl:function>
  <!-- 20261211 Claude (SG decision 2026-12-11, option 1): the FHIR value for a period's end. When the
       start is a date (year, month or day, no time) and the end is more precise but falls in that same
       year, month or day, the end is cut to the start's precision: low 20261202 with high
       20261202235900+0000 gives end 2026-12-02, not 2026-12-02T23:59:00+00:00. FHIRPath cannot order two
       values of different precision that agree at the coarser one, so the validator fails per-1 on the
       uncut pair although the CDA is valid (seen in a production eICR's encompassingEncounter). An end on
       a later date, an end at the same precision, or a period with no low is written in full as before.
       Callers still test lcg:highIsNotBeforeLow first. -->
  <xsl:function name="lcg:periodEnd" as="xs:string">
    <xsl:param name="high" as="xs:string" />
    <xsl:param name="low" as="xs:string?" />
    <xsl:variable name="vEnd" as="xs:string" select="lcg:cdaTS2date($high)" />
    <xsl:variable name="vStart" as="xs:string?" select="if (normalize-space($low)) then lcg:cdaTS2date($low) else ()" />
    <xsl:sequence
      select="if (exists($vStart) and not(contains($vStart, 'T')) and string-length($vEnd) gt string-length($vStart)
                  and substring($vEnd, 1, string-length($vStart)) eq $vStart)
              then $vStart else $vEnd" />
  </xsl:function>
  <!-- FUNCTION:  to convert CDA TS to FHIR date -->
  <xsl:function name="lcg:cdaTS2date" as="xs:string">
    <!-- the FHIR specification allows ignoring seconds, but the FHIR XSD does not -->
    <!-- set seconds to 0 for simplicity, unless seconds are in the CDA time -->
    <xsl:param name="cdaTS" as="xs:string" />
    <xsl:variable name="date" as="xs:string" select="lcg:dateFromcdaTS($cdaTS)" />
    <!-- Get a seconds value if there is one -->
    <xsl:variable name="vSeconds">
      <xsl:choose>
        <xsl:when test="substring($cdaTS, 13, 6) and matches(substring($cdaTS, 13, 6), '\.')">
          <xsl:sequence select="concat(':', substring($cdaTS, 13, 6))" />
        </xsl:when>
        <xsl:when test="substring($cdaTS, 13, 5) and matches(substring($cdaTS, 13, 5), '\.')">
          <xsl:sequence select="concat(':', substring($cdaTS, 13, 5), '0')" />
        </xsl:when>
        <xsl:when test="substring($cdaTS, 13, 4) and matches(substring($cdaTS, 13, 4), '\.')">
          <xsl:sequence select="concat(':', substring($cdaTS, 13, 4), '00')" />
        </xsl:when>
        <!-- 20260811 Claude (CDAFHIR-001, seconds): these two branches used to append '.000'. A CDA TS
             that states whole seconds does not state milliseconds, and one that states neither states
             neither - emitting '.000' asserted a precision the source never gave. The ':00' below is
             still a fabrication, but an unavoidable one: the FHIR XSD requires a seconds field once a
             time is present at all. A source that really does carry a fraction keeps it, via the three
             branches above. -->
        <xsl:when test="substring($cdaTS, 13, 2) and not(matches(substring($cdaTS, 13, 2), '[-+]'))">
          <xsl:sequence select="concat(':', substring($cdaTS, 13, 2))" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:sequence select="':00'" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:choose>
      <!-- If there is a + or - this has a TZ -->
      <xsl:when test="matches($cdaTS, '[-+]')">
        <xsl:variable name="time" select="concat(substring($cdaTS, 9, 2), ':', substring($cdaTS, 11, 2), $vSeconds)" as="xs:string" />
        <xsl:variable name="timezone" as="xs:string">
          <xsl:choose>
            <xsl:when test="contains($cdaTS, '-')">
              <xsl:sequence select="concat('-', substring(substring-after($cdaTS, '-'), 1, 2), ':', substring(substring-after($cdaTS, '-'), 3, 2))" />
            </xsl:when>
            <xsl:when test="contains($cdaTS, '+')">
              <xsl:sequence select="concat('+', substring(substring-after($cdaTS, '+'), 1, 2), ':', substring(substring-after($cdaTS, '+'), 3, 2))" />
            </xsl:when>
          </xsl:choose>
        </xsl:variable>
        <xsl:sequence select="concat($date, 'T', $time, $timezone)" />
      </xsl:when>
      <!-- check to make sure the xs:time will work, otherwise this will crash -->
      <!-- 20260810 Claude (CDAFHIR-001): the TS carries no offset of its own, so take the document's
           (see $gvDocumentTimezone). This used to be adjust-time-to-timezone() with no second
           argument, which stamps the offset of whatever MACHINE ran the transform - so the same
           document produced '+10:00' on a developer's laptop and '+00:00' in CI, and neither had
           anything to do with the sending facility. The wall-clock digits are unchanged either way:
           adjust-time-to-timezone ATTACHES the implicit timezone to a timezone-less xs:time rather
           than converting it, so this rewrite moves only the suffix. -->
      <!-- 20260811 Claude (CDAFHIR-001, seconds): use $vSeconds, exactly as the offset-bearing branch
           above does. This branch used to hard-code ':00', so a source stating whole seconds lost
           them - 20170116154714 became 15:47:00. The two branches now produce the same shape for the
           same input, which is what stops this diverging again. Note both fabricate '.000' when the
           source states no fractional part; that padding is unavoidable for the HHMM-only sources
           (the FHIR XSD requires a seconds field) and is kept identical across the two branches
           rather than being made honest in one and not the other. -->
      <xsl:when test="string-length($cdaTS) > 8 and concat(substring($cdaTS, 9, 2), ':', substring($cdaTS, 11, 2), $vSeconds) castable as xs:time">
        <xsl:sequence select="concat($date, 'T', substring($cdaTS, 9, 2), ':', substring($cdaTS, 11, 2), $vSeconds, $gvDocumentTimezone)" />
      </xsl:when>
      <xsl:otherwise>
        <xsl:sequence select="$date" />
      </xsl:otherwise>
    </xsl:choose>
  </xsl:function>
  <xsl:template name="TS2Date">
    <xsl:param name="ts" />
    <xsl:param name="date-only" select="false()" />
    <xsl:variable name="without-offset">
      <xsl:choose>
        <xsl:when test="contains($ts, '-')">
          <xsl:value-of select="substring-before(translate($ts, 'T', ''), '-')" />
        </xsl:when>
        <xsl:when test="contains($ts, '+')">
          <xsl:value-of select="substring-before(translate($ts, 'T', ''), '+')" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$ts" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="default-date-part">
      <xsl:choose>
        <xsl:when test="$date-only" />
        <xsl:otherwise>01</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="default-time-part">
      <xsl:choose>
        <xsl:when test="$date-only" />
        <xsl:otherwise>00</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="year" select="substring($without-offset, 1, 4)" />
    <xsl:variable name="month">
      <xsl:choose>
        <xsl:when test="substring($without-offset, 5, 2)">
          <xsl:value-of select="substring($without-offset, 5, 2)" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$default-date-part" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="day">
      <xsl:choose>
        <xsl:when test="substring($without-offset, 7, 2)">
          <xsl:value-of select="substring($without-offset, 7, 2)" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$default-date-part" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="hour">
      <xsl:choose>
        <xsl:when test="substring($without-offset, 9, 2)">
          <xsl:value-of select="substring($without-offset, 9, 2)" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$default-time-part" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="minute">
      <xsl:choose>
        <xsl:when test="substring($without-offset, 11, 2)">
          <xsl:value-of select="substring($without-offset, 11, 2)" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$default-time-part" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="second">
      <xsl:choose>
        <xsl:when test="substring($without-offset, 13, 2)">
          <xsl:value-of select="substring($without-offset, 13, 2)" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="$default-time-part" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="offset-direction">
      <xsl:if test="contains($ts, '-')">-</xsl:if>
      <xsl:if test="contains($ts, '+')">+</xsl:if>
    </xsl:variable>
    <xsl:variable name="offset">
      <xsl:choose>
        <xsl:when test="contains($ts, '-')">
          <xsl:value-of select="translate(substring-after($ts, '-'), ':', '')" />
        </xsl:when>
        <xsl:when test="contains($ts, '+')">
          <xsl:value-of select="translate(substring-after($ts, '+'), ':', '')" />
        </xsl:when>
        <xsl:otherwise />
      </xsl:choose>
    </xsl:variable>
    <xsl:value-of select="$year" />
    <xsl:if test="$month != ''">
      <xsl:text>-</xsl:text>
      <xsl:value-of select="$month" />
    </xsl:if>
    <xsl:if test="$day != ''">
      <xsl:text>-</xsl:text>
      <xsl:value-of select="$day" />
    </xsl:if>
    <!-- add the time, timezone, 'Z', etc, only if full dateTime -->
    <xsl:if test="not($date-only)">
      <xsl:if test="$hour != ''">
        <xsl:text>T</xsl:text>
        <xsl:value-of select="$hour" />
      </xsl:if>
      <xsl:if test="$minute != ''">
        <xsl:text>:</xsl:text>
        <xsl:value-of select="$minute" />
      </xsl:if>
      <xsl:if test="$second != ''">
        <xsl:text>:</xsl:text>
        <xsl:value-of select="$second" />
      </xsl:if>
      <xsl:choose>
        <xsl:when test="string-length($offset) = 2">
          <xsl:variable name="offset-hour" select="substring($offset, 1, 2)" />
          <xsl:value-of select="concat($offset-direction, $offset-hour, ':00')" />
        </xsl:when>
        <xsl:when test="string-length($offset) = 4">
          <xsl:variable name="offset-hour" select="substring($offset, 1, 2)" />
          <xsl:variable name="offset-minute" select="substring($offset, 3, 2)" />
          <xsl:value-of select="concat($offset-direction, $offset-hour, ':', $offset-minute)" />
        </xsl:when>
        <xsl:otherwise>Z</xsl:otherwise>
      </xsl:choose>
    </xsl:if>
  </xsl:template>
  <!-- TEMPLATE: time -->
  <xsl:template match="cda:time[cda:low/@value or cda:high/@value]">
    <xsl:choose>
      <xsl:when test="cda:low/@value or cda:high/@value">
        <period>
          <xsl:if test="cda:low/@value">
            <start value="{lcg:cdaTS2date(cda:low/@value)}" />
          </xsl:if>
          <xsl:if test="cda:high/@value and lcg:highIsNotBeforeLow(cda:high/@value, cda:low/@value)">
            <end value="{lcg:periodEnd(cda:high/@value, cda:low/@value)}" />
          </xsl:if>
        </period>
      </xsl:when>
      <xsl:otherwise>
        <xsl:comment>WARNING: Unable to map usablePeriod to a FHIR period</xsl:comment>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <!-- TEMPLATE: usablePeriod -->
  <xsl:template match="cda:useablePeriod[@value or cda:low/@value or cda:high/@value]">
    <xsl:choose>
      <xsl:when test="@value">
        <period>
          <start value="{lcg:cdaTS2date(@value)}" />
          <end value="{lcg:cdaTS2date(@value)}" />
        </period>
      </xsl:when>
      <xsl:when test="cda:low/@value or cda:high/@value">
        <period>
          <xsl:if test="cda:low/@value">
            <start value="{lcg:cdaTS2date(cda:low/@value)}" />
          </xsl:if>
          <xsl:if test="cda:high/@value and lcg:highIsNotBeforeLow(cda:high/@value, cda:low/@value)">
            <end value="{lcg:periodEnd(cda:high/@value, cda:low/@value)}" />
          </xsl:if>
        </period>
      </xsl:when>
      <xsl:otherwise>
        <xsl:comment>WARNING: Unable to map usablePeriod to a FHIR period</xsl:comment>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="cda:birthTime | sdtc:birthTime">
    <xsl:param name="pElementName">birthDate</xsl:param>
    <!-- 20260824 Claude (B1): guard value-bearing elements so an absent/empty source attribute
         can never emit value="" (or, for typed functions like lcg:dateFromcdaTS, a runtime type
         error). Guards sit at the ELEMENT level so no bare element is left behind (ele-1).
         Same pattern applied at the other B1 sites in this file. -->
    <xsl:if test="not(@nullFlavor) and @value">
      <xsl:element name="{$pElementName}">
        <xsl:attribute name="value" select="lcg:dateFromcdaTS(@value)" />
      </xsl:element>
    </xsl:if>
  </xsl:template>
  <xsl:template match="cda:effectiveTime | cda:time" mode="instant">
    <xsl:param name="pElementName">date</xsl:param>
    <xsl:param name="pDataType" />
    <xsl:choose>
      <xsl:when test="./@value and not(cda:low) and not(cda:center)">
        <xsl:element name="{$pElementName}">
          <xsl:variable name="vValue">
            <xsl:value-of select="lcg:cdaTS2date(./@value)" />
          </xsl:variable>
          <xsl:attribute name="value">
            <xsl:choose>
              <xsl:when test="$pDataType = 'instant' and string-length($vValue) = 10">
                <xsl:value-of select="concat($vValue, 'T00:00:00Z')" />
              </xsl:when>
              <xsl:otherwise>
                <xsl:value-of select="$vValue" />
              </xsl:otherwise>
            </xsl:choose>
          </xsl:attribute>
        </xsl:element>
      </xsl:when>
      <xsl:when test="cda:low/@value and not(@value) and not(cda:center)">
        <xsl:element name="{$pElementName}">
          <xsl:attribute name="value">
            <xsl:value-of select="lcg:cdaTS2date(cda:low/@value)" />
          </xsl:attribute>
        </xsl:element>
      </xsl:when>
      <xsl:when test="cda:center/@value and not(@value) and not(cda:low)">
        <xsl:element name="{$pElementName}">
          <xsl:attribute name="value">
            <xsl:value-of select="lcg:cdaTS2date(cda:center/@value)" />
          </xsl:attribute>
        </xsl:element>
      </xsl:when>
      <xsl:otherwise />
    </xsl:choose>
  </xsl:template>
  <!-- 20260821 Claude (item 058): cda:phase added - a PIVL_TS effectiveTime's phase carries the
       low/high boundary and reuses this template via the dispatcher's new PIVL branch -->
  <xsl:template match="cda:effectiveTime[@value or cda:low or cda:high] | cda:time[@value or cda:low or cda:high] | cda:phase[@value or cda:low or cda:high]" mode="period">
    <xsl:param name="pElementName">period</xsl:param>
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C20): never write a Period with nothing
         in it (an element needs a value or children). The known shape that did so, a lone null-flavored
         high, is now handled in effectiveTimeInner; this guard covers any shape that is still not handled. -->
    <xsl:variable name="vInner">
      <xsl:call-template name="effectiveTimeInner" />
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="$vInner/*">
        <xsl:element name="{$pElementName}">
          <xsl:copy-of select="$vInner/node()" />
        </xsl:element>
      </xsl:when>
      <xsl:otherwise>
        <xsl:copy-of select="$vInner/comment()" />
        <xsl:comment>WARNING: <xsl:value-of select="$pElementName" /> not written: the CDA <xsl:value-of select="local-name()" /> has no start or end that can be carried</xsl:comment>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="cda:effectiveTime | cda:time" mode="timingPeriod">
    <timingPeriod>
      <xsl:call-template name="effectiveTimeInner" />
    </timingPeriod>
  </xsl:template>
  <xsl:template match="cda:effectiveTime" mode="whenGiven">
    <whenGiven>
      <xsl:call-template name="effectiveTimeInner" />
    </whenGiven>
  </xsl:template>
  <xsl:template match="cda:effectiveTime" mode="event">
    <event>
      <xsl:call-template name="effectiveTimeInner" />
    </event>
  </xsl:template>
  <xsl:template match="cda:effectiveTime[@operator = 'A']">
    <repeat>
      <frequency value="1" />
      <xsl:choose>
        <xsl:when test="cda:period/@value and not(cda:period/cda:low) and not(cda:period/cda:high)">
          <duration>
            <xsl:attribute name="value">
              <xsl:value-of select="lcg:fhirDecimal(cda:period/@value)" />
            </xsl:attribute>
          </duration>
        </xsl:when>
        <xsl:when test="not(cda:period/@value) and cda:period/cda:low/@value">
          <duration>
            <xsl:attribute name="value">
              <xsl:value-of select="lcg:fhirDecimal(cda:period/cda:low/@value)" />
            </xsl:attribute>
          </duration>
        </xsl:when>
        <xsl:when test="not(cda:period/@value) and not(cda:period/cda:low/@value) and cda:period/cda:high/@value">
          <duration>
            <xsl:attribute name="value">
              <xsl:value-of select="lcg:fhirDecimal(cda:period/cda:high/@value)" />
            </xsl:attribute>
          </duration>
        </xsl:when>
      </xsl:choose>
      <xsl:choose>
        <xsl:when test="cda:period/@unit and not(cda:period/cda:low) and not(cda:period/cda:high)">
          <units>
            <xsl:attribute name="value">
              <xsl:value-of select="cda:period/@unit" />
            </xsl:attribute>
          </units>
        </xsl:when>
        <xsl:when test="not(cda:period/@unit) and cda:period/cda:low/@unit">
          <units>
            <xsl:attribute name="value">
              <xsl:value-of select="cda:period/cda:low/@unit" />
            </xsl:attribute>
          </units>
        </xsl:when>
        <xsl:when test="not(cda:period/@unit) and not(cda:period/cda:low/@unit) and cda:period/cda:high/@unit">
          <units>
            <xsl:attribute name="value">
              <xsl:value-of select="cda:period/cda:high/@unit" />
            </xsl:attribute>
          </units>
        </xsl:when>
      </xsl:choose>
    </repeat>
  </xsl:template>
  <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A2): Observation.issued is an instant
       and optional. When the document time has no time of day it is not emitted (it used to come out as
       a bare date, which is not a valid instant); no time of day is invented for it. -->
  <xsl:template match="cda:ClinicalDocument/cda:effectiveTime" mode="observation">
    <xsl:choose>
      <xsl:when test="@value and not(contains(lcg:cdaTS2date(@value), 'T'))">
        <xsl:comment>INFO: document effective time has no time of day, so it is not used as issued (an instant)</xsl:comment>
      </xsl:when>
      <xsl:otherwise>
        <xsl:comment>INFO: Using document effective time as issued date</xsl:comment>
        <xsl:apply-templates select="." mode="instant">
          <xsl:with-param name="pElementName">issued</xsl:with-param>
        </xsl:apply-templates>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template name="effectiveTimeInner">
    <xsl:if test="cda:width/@value and cda:width/@unit = 'weeks' and cda:high">
      <xsl:choose>
        <!-- need this to fail gracefully if an invalid date -->
        <xsl:when test="concat(substring(cda:high/@value, 1, 4), '-', substring(cda:high/@value, 5, 2), '-', substring(cda:high/@value, 7, 2)) castable as xs:date">
          <!-- Convert date string into date - only care about the first 8 chars -->
          <xsl:variable name="vDate" select="xs:date(concat(substring(cda:high/@value, 1, 4), '-', substring(cda:high/@value, 5, 2), '-', substring(cda:high/@value, 7, 2)))" />
          <xsl:variable name="vNumDays" select="7 * cda:width/@value" />
          <!-- Subtract number of days from start date -->
          <xsl:variable name="vStartDate" select="format-date(($vDate - $vNumDays * xs:dayTimeDuration('P1D')), '[Y][M][D]')" />
          <!-- Convert back to a string for futher processing -->
          <start value="{lcg:cdaTS2date($vStartDate)}" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:comment>WARNING: Invalid source date</xsl:comment>
          <start>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <xsl:element name="valueCode">
                <xsl:attribute name="value">unknown</xsl:attribute>
              </xsl:element>
            </extension>
          </start>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:if>
    <xsl:if test="cda:low[@value]">
      <start value="{lcg:cdaTS2date(cda:low/@value)}" />
    </xsl:if>
    <xsl:if test="cda:high[@value] and lcg:highIsNotBeforeLow(cda:high/@value, cda:low/@value)">
      <end value="{lcg:periodEnd(cda:high/@value, cda:low/@value)}" />
    </xsl:if>
    <xsl:if test="@value and not(cda:low/@value)">
      <start value="{lcg:cdaTS2date(@value)}" />
      <end value="{lcg:cdaTS2date(@value)}" />
    </xsl:if>
    <xsl:if test="cda:center/@value and not(cda:width/@value)">
      <start value="{lcg:cdaTS2date(cda:center/@value)}" />
      <end value="{lcg:cdaTS2date(cda:center/@value)}" />
    </xsl:if>
    <xsl:if test="not(@value) and cda:low/@nullFlavor and cda:high/@nullFlavor">
      <start>
        <xsl:apply-templates select="cda:low/@nullFlavor" mode="data-absent-reason-extension" />
      </start>
      <!-- 20261125 Claude (RT-C20): the end carries the high's own nullFlavor (it reused the low's) -->
      <end>
        <xsl:apply-templates select="cda:high/@nullFlavor" mode="data-absent-reason-extension" />
      </end>
    </xsl:if>
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C20): only a null-flavored high (no low at
         all) matched no branch and left the Period empty. The end now carries a data-absent-reason, as a
         null-flavored low on its own already does for start (next branch). -->
    <xsl:if test="not(@value) and not(cda:low) and cda:high/@nullFlavor and not(cda:high/@value)">
      <end>
        <xsl:apply-templates select="cda:high/@nullFlavor" mode="data-absent-reason-extension" />
      </end>
    </xsl:if>
    <xsl:if test="not(@value) and cda:low/@nullFlavor and not(cda:high)">
      <start>
        <xsl:apply-templates select="cda:low/@nullFlavor" mode="data-absent-reason-extension" />
      </start>
    </xsl:if>
  </xsl:template>
  
  <!-- TEMPLATE: If effectiveTime has no mode figure out what mode it's supposed to have -->
  <xsl:template match="cda:effectiveTime | cda:time" priority="-1">
    <xsl:param name="pStartElementName" />
    <xsl:choose>
      <xsl:when test="cda:width and cda:high">
        <xsl:apply-templates select="." mode="period">
          <xsl:with-param name="pElementName" select="concat($pStartElementName, 'Period')" />
        </xsl:apply-templates>
      </xsl:when>
      <xsl:when test="@xsi:type = 'IVL_TS'">
        <xsl:apply-templates select="." mode="period">
          <xsl:with-param name="pElementName" select="concat($pStartElementName, 'Period')" />
        </xsl:apply-templates>
      </xsl:when>
      <xsl:when test="cda:low or cda:high">
        <xsl:apply-templates select="." mode="period">
          <xsl:with-param name="pElementName" select="concat($pStartElementName, 'Period')" />
        </xsl:apply-templates>
      </xsl:when>
      <xsl:when test="@value">
        <xsl:apply-templates select="." mode="instant">
          <xsl:with-param name="pElementName" select="concat($pStartElementName, 'DateTime')" />
        </xsl:apply-templates>
      </xsl:when>
      <!-- 20260821 Claude (item 058): PIVL_TS (periodic interval) previously matched NOTHING here and
           emitted only a warning comment - a travel-history act with "period 3 wk / phase ending
           20251021" produced no effective[x] at all, violating us-ph-travel-history's 1..1 (live in
           the Pertussis corpus eICR). The phase boundary is the only part a dateTime/Period can carry,
           so the phase's low/high map to a Period; the repetition frequency has no representation in
           effective[x] and is noted in a comment rather than silently dropped. -->
      <xsl:when test="@xsi:type = 'PIVL_TS' and cda:phase[cda:low/@value or cda:high/@value]">
        <xsl:apply-templates select="cda:phase" mode="period">
          <xsl:with-param name="pElementName" select="concat($pStartElementName, 'Period')" />
        </xsl:apply-templates>
        <xsl:if test="cda:period/@value">
          <xsl:comment>INFO: PIVL_TS repetition (every <xsl:value-of select="cda:period/@value" /> <xsl:value-of select="cda:period/@unit" />) is not representable in effective[x]</xsl:comment>
        </xsl:if>
      </xsl:when>
      <xsl:when test="@nullFlavor">
        <xsl:comment>INFO: CDA effectiveTime/time was null</xsl:comment>
        <!--                <xsl:copy />-->
      </xsl:when>
      <xsl:otherwise>
        <xsl:comment>WARNING: Unknown effective time format</xsl:comment>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <!-- 20261211 Claude (SG decision 2026-12-11, option 1): a CDA number written as a valid FHIR decimal.
       CDA allows forms FHIR does not: no digit before the decimal point (".5", "-.5"), a leading plus
       sign ("+5"), no digit after the point ("5."). They become "0.5", "-0.5", "5" and "5". The number
       itself is never changed and nothing is rounded; anything else is returned as sent, trimmed.
       Use this wherever a CDA @value is written to a FHIR decimal (Quantity.value, timing period, ...). -->
  <xsl:function name="lcg:fhirDecimal" as="xs:string">
    <xsl:param name="pValue" as="xs:string?" />
    <xsl:variable name="vNoPlus" select="replace(normalize-space($pValue), '^\+([0-9.])', '$1')" />
    <xsl:variable name="vLeadingZero" select="replace($vNoPlus, '^(-?)\.([0-9])', '$10.$2')" />
    <xsl:sequence select="replace($vLeadingZero, '^(-?[0-9]+)\.$', '$1')" />
  </xsl:function>
  <!-- TEMPLATE: Add a leading zero to a real number that start with .
         FHIR doesn't like values such as ".4"
       20261211 Claude: now lcg:fhirDecimal (above), which also handles a sign and ".0"; kept for its callers. -->
  <xsl:template name="add-leading-zero-to-real">
    <xsl:param name="pValue" />
    <xsl:value-of select="lcg:fhirDecimal(string($pValue))" />
  </xsl:template>
  <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C4): units of dose and rate quantities
       that are known to be valid UCUM. A doseQuantity / rateQuantity whose @unit is on this list also gets
       Quantity.system http://unitsofmeasure.org and Quantity.code, so the quantity is computable. Any other
       unit (real documents carry "Unknown", "capsule", "ml" ...) is written exactly as before, as unit text
       only, because asserting UCUM for it would be untrue and would fail validation. The list is the UCUM
       units found in the sample corpus; add to it only units that are valid UCUM, case-sensitively. -->
  <xsl:variable name="gvKnownUcumUnits" as="xs:string*"
    select="('mg', 'g', 'mL', 'ug', 'mg/h', 'mU/min', 'U', '1', '10^6.U', '{capsule}')" />
  <!-- TEMPLATE: doseQuantity -->
  <xsl:template match="cda:doseQuantity | cda:rateQuantity">
    <!-- RG: Refactoring note - Look for use of this template, and see if we can refactor the whole Dosage datatype out of the resources and into this file -->
    <xsl:param name="pElementName">doseQuantity</xsl:param>
    <!-- 20261130 Claude (SG decision 2026-11-30): name of the Range element to write when the quantity is
         given as low/high (doseRange, rateRange). Callers whose FHIR target has no range form
         (MedicationAdministration dose/rate, Immunization.doseQuantity) do not pass it, and a range
         then gives no element, only a comment. -->
    <xsl:param name="pRangeElementName" />
    <!-- 20261125 Claude (SG decision 2026-11-25): a null-flavored dose or rate quantity gives no element. That was
         already the behaviour for every caller: all of them passed pSimpleQuantity true, so the branch that wrote
         a nullFlavor as Quantity.code never ran (and was wrong: a display word such as "Unknown" as the code,
         against the v3-NullFlavor system, with code before system). The parameter and that branch are removed. -->
    <!-- 20261130 Claude (SG decision 2026-11-30): the element is written only when there is a value. A range
         (low/high, conformant CDA) used to give an empty element, or a unit with no value. -->
    <xsl:choose>
      <xsl:when test="@nullFlavor" />
      <xsl:when test="@value">
        <xsl:element name="{$pElementName}">
          <xsl:call-template name="dose-quantity-content">
            <xsl:with-param name="pValue" select="@value" />
            <xsl:with-param name="pUnit" select="@unit" />
          </xsl:call-template>
        </xsl:element>
      </xsl:when>
      <xsl:when test="(cda:low/@value or cda:high/@value) and string-length($pRangeElementName) > 0">
        <xsl:variable name="vOuterUnit" select="@unit" />
        <xsl:element name="{$pRangeElementName}">
          <xsl:for-each select="cda:low[@value], cda:high[@value]">
            <xsl:element name="{local-name()}">
              <xsl:call-template name="dose-quantity-content">
                <xsl:with-param name="pValue" select="@value" />
                <xsl:with-param name="pUnit" select="(@unit, $vOuterUnit)[1]" />
              </xsl:call-template>
            </xsl:element>
          </xsl:for-each>
        </xsl:element>
      </xsl:when>
      <xsl:when test="cda:low/@value or cda:high/@value">
        <xsl:comment>WARNING: <xsl:value-of select="local-name()" /> given as a range is not carried: <xsl:value-of select="$pElementName" /> has no range form in FHIR</xsl:comment>
      </xsl:when>
    </xsl:choose>
  </xsl:template>
  <!-- value, unit and (RT-C4) system and code for a known UCUM unit (see $gvKnownUcumUnits above) -->
  <xsl:template name="dose-quantity-content">
    <xsl:param name="pValue" />
    <xsl:param name="pUnit" />
    <value>
      <xsl:attribute name="value">
        <xsl:call-template name="add-leading-zero-to-real">
          <xsl:with-param name="pValue" select="$pValue" />
        </xsl:call-template>
      </xsl:attribute>
    </value>
    <xsl:if test="$pUnit">
      <unit value="{$pUnit}" />
    </xsl:if>
    <xsl:if test="$pUnit = $gvKnownUcumUnits">
      <system value="http://unitsofmeasure.org" />
      <code value="{$pUnit}" />
    </xsl:if>
  </xsl:template>
  <!-- TEMPLATE: name -->
  <xsl:template match="cda:name" mode="display">
    <xsl:if test="cda:prefix">
      <xsl:value-of select="cda:prefix" />
      <xsl:text> </xsl:text>
    </xsl:if>
    <xsl:choose>
      <xsl:when test="cda:family and cda:given">
        <xsl:for-each select="cda:given">
          <xsl:value-of select="." />
          <xsl:text> </xsl:text>
        </xsl:for-each>
        <xsl:value-of select="cda:family/text()" />
      </xsl:when>
      <xsl:when test="cda:given and not(cda:family)">
        <xsl:value-of select="cda:given" />
      </xsl:when>
      <xsl:when test="cda:family and not(cda:given)">
        <xsl:value-of select="cda:family/text()" />
      </xsl:when>
      <xsl:otherwise>NAME NOT GIVEN</xsl:otherwise>
    </xsl:choose>
    <xsl:if test="cda:suffix">
      <xsl:text>, </xsl:text>
      <xsl:value-of select="cda:suffix" />
    </xsl:if>
  </xsl:template>
  <!-- TEMPLATE: name -->
  <xsl:template match="cda:name[not(@nullFlavor)]">
    <xsl:param name="pFamilyRequired" select="false()" />
    <xsl:variable name="name-string">
      <xsl:for-each select="text() | cda:*">
        <xsl:value-of select="normalize-space(.)" />
      </xsl:for-each>
    </xsl:variable>
    <xsl:variable name="use">
      <xsl:choose>
        <xsl:when test="@use = 'L'">usual</xsl:when>
        <xsl:when test="@use = 'P'">nickname</xsl:when>
        <xsl:when test="descendant::*/@qualifier = 'BR'">maiden</xsl:when>
      </xsl:choose>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="string-length(normalize-space($name-string)) > 0">
        <name>
          <xsl:if test="string-length($use) > 0">
            <use value="{$use}" />
          </xsl:if>
          <!--<xsl:if test="string-length(normalize-space(.)) > 0">
                        <xsl:choose>
                            <xsl:when test="cda:*">
                                <text>
                                    <xsl:attribute name="value">
                                        <xsl:value-of select="normalize-space(cda:family)" />
                                        <xsl:text>,</xsl:text>
                                        <xsl:for-each select="cda:suffix">
                                            <xsl:text> </xsl:text>
                                            <xsl:value-of select="normalize-space(.)" />
                                            <xsl-text>,</xsl-text>
                                        </xsl:for-each>
                                        <xsl:for-each select="cda:prefix">
                                            <xsl:text> </xsl:text>
                                            <xsl:value-of select="normalize-space(.)" />
                                        </xsl:for-each>
                                        <xsl:for-each select="cda:given">
                                            <xsl:text> </xsl:text>
                                            <xsl:value-of select="normalize-space(.)" />
                                        </xsl:for-each>
                                        <xsl:if test="string-length($use) > 0">
                                            <text> (</text>
                                            <xsl:value-of select="$use" />
                                            <text> name)</text>
                                        </xsl:if>
                                    </xsl:attribute>
                                </text>
                            </xsl:when>
                            <xsl:otherwise>
                                <text value="{$name-string}" />
                            </xsl:otherwise>
                        </xsl:choose>
                    </xsl:if>-->
          <!-- 20261130 Claude (SG decision 2026-11-30): a name that holds text and no name parts. US Realm Person
               Name (PN.US.FIELDED) allows a plain string for everyone except the patient (CONF:81-9371: "The
               content of name SHALL be either a conformant Patient Name, or a string"). Only the parts were
               read, so a provider named this way arrived as family "unknown" with the name lost, and a
               patient named this way (not conformant: the patient name must be fielded) got an empty name
               element, which is invalid FHIR. The string now goes to HumanName.text. Nothing is parsed out
               of it: family and given are not invented. text comes before family in HumanName. -->
          <xsl:if test="not(cda:*[normalize-space()]) and normalize-space(string-join(text(), ' '))">
            <text value="{normalize-space(string-join(text(), ' '))}" />
          </xsl:if>
          <xsl:choose>
            <!-- US Core Practitioner requires a Family, so if it's not present add a DAR
                                 pFamilyRequired parameter = true()-->
            <xsl:when test="string-length(cda:family) &gt; 0">
              <family value="{cda:family}" />
            </xsl:when>
            <xsl:when test="$pFamilyRequired">
              <family>
                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                  <valueCode value="unknown" />
                </extension>
              </family>
            </xsl:when>
            <xsl:otherwise />
          </xsl:choose>
          <!--</xsl:for-each>-->
          <xsl:for-each select="cda:given">
            <xsl:if test="string-length(.) &gt; 0">
              <given value="{.}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:prefix">
            <xsl:if test="string-length(.) &gt; 0">
              <prefix value="{.}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:suffix">
            <xsl:if test="string-length(.) &gt; 0">
              <suffix value="{.}" />
            </xsl:if>
          </xsl:for-each>
        </name>
      </xsl:when>
      <xsl:when test="cda:*[@nullFlavor]">
        <name>
          <xsl:for-each select="cda:family">
            <xsl:if test="@nullFlavor">
              <family>
                <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
              </family>
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:given">
            <xsl:if test="@nullFlavor">
              <given>
                <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
              </given>
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:prefix">
            <xsl:if test="@nullFlavor">
              <prefix>
                <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
              </prefix>
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:suffix">
            <xsl:if test="@nullFlavor">
              <suffix>
                <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
              </suffix>
            </xsl:if>
          </xsl:for-each>
        </name>
      </xsl:when>
    </xsl:choose>
  </xsl:template>
  <!-- TEMPLATE: telecom -->
  <xsl:template match="cda:telecom">
    <xsl:variable name="type">
      <xsl:choose>
        <xsl:when test="contains(@value, ':')">
          <xsl:value-of select="substring-before(@value, ':')" />
        </xsl:when>
        <xsl:otherwise>tel</xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="value">
      <xsl:choose>
        <xsl:when test="contains(@value, 'http')">
          <xsl:value-of select="normalize-space(@value)" />
        </xsl:when>
        <xsl:when test="contains(@value, ':')">
          <!-- Added normalize-space to trim spaces -->
          <xsl:value-of select="normalize-space(substring-after(@value, ':'))" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="@value" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:choose>
      <!-- 20261203 Claude (SG decision 2026-12-03): a telecom with neither a value nor a nullFlavor is not
           conformant (an unknown required element must carry a nullFlavor). It used to give a ContactPoint
           whose value was the literal text "Unknown"; an empty @value gave an empty value. It now gives
           nothing but this comment. -->
      <xsl:when test="not(@nullFlavor) and not(normalize-space(@value))">
        <xsl:comment>WARNING: telecom with no value and no nullFlavor is not carried</xsl:comment>
      </xsl:when>
      <xsl:when test="@nullFlavor">
        <telecom>
          <!-- US Core forces a system value if telecom is present -->
          <system value="other" />
          <value>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </value>
        </telecom>
      </xsl:when>
      <xsl:otherwise>
        <telecom>
          <system>
            <xsl:attribute name="value">
              <xsl:choose>
                <xsl:when test="lower-case($type) = 'tel'">phone</xsl:when>
                <xsl:when test="lower-case($type) = 'mailto'">email</xsl:when>
                <xsl:when test="lower-case($type) = 'http'">url</xsl:when>
                <xsl:when test="lower-case($type) = 'https'">url</xsl:when>
                <xsl:otherwise>
                  <xsl:value-of select="lower-case($type)" />
                </xsl:otherwise>
              </xsl:choose>
            </xsl:attribute>
          </system>
          <value>
            <xsl:attribute name="value">
              <xsl:value-of select="$value" />
            </xsl:attribute>
          </value>
          <xsl:if test="@use">
            <use>
              <xsl:attribute name="value">
                <xsl:choose>
                  <xsl:when test="@use = 'H' or @use = 'HP' or @use = 'HV'">home</xsl:when>
                  <xsl:when test="@use = 'WP' or @use = 'DIR' or @use = 'PUB'">work</xsl:when>
                  <xsl:when test="@use = 'MC'">mobile</xsl:when>
                  <!-- 20261203 Claude (SG decision 2026-12-03): TMP gives 'temp' for every telecom. A use with
                       no rule of its own (AS, EC, PG, BAD, several codes together, anything else) gives
                       'home' on the patient's own telecom and on a guardian's, and 'work' everywhere
                       else (was 'work' for all). -->
                  <xsl:when test="@use = 'TMP'">temp</xsl:when>
                  <xsl:when test="parent::cda:patientRole or parent::cda:guardian">home</xsl:when>
                  <!-- default to work -->
                  <xsl:otherwise>work</xsl:otherwise>
                </xsl:choose>
              </xsl:attribute>
            </use>
          </xsl:if>
          <xsl:apply-templates select="cda:useablePeriod" />
        </telecom>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <!-- Address.use and Address.type from addr/@use (context: the cda:addr).
       20261203 Claude (SG decisions 2026-12-03), replacing three copies of one rule whose default was 'work':
       - the birthplace address (birthplace/place/addr) gets neither: a birthplace is not a contact address;
       - H, HP, HV give use 'home'; WP, DIR, PUB give use 'work' (unchanged);
       - TMP gives use 'temp';
       - PHYS and PST say what kind of address it is, not whose: type 'physical' / 'postal' and no use;
       - any other use (BAD, CONF, several codes together, anything else) gives use 'home' on the
         patient's own address (parent patientRole) and on a guardian's, and 'work' everywhere else. -->
  <xsl:template name="address-use-and-type">
    <xsl:if test="@use and not(parent::cda:place/parent::cda:birthplace)">
      <xsl:choose>
        <xsl:when test="@use = 'H' or @use = 'HP' or @use = 'HV'">
          <use value="home" />
        </xsl:when>
        <xsl:when test="@use = 'WP' or @use = 'DIR' or @use = 'PUB'">
          <use value="work" />
        </xsl:when>
        <xsl:when test="@use = 'TMP'">
          <use value="temp" />
        </xsl:when>
        <xsl:when test="@use = 'PHYS'">
          <type value="physical" />
        </xsl:when>
        <xsl:when test="@use = 'PST'">
          <type value="postal" />
        </xsl:when>
        <xsl:when test="parent::cda:patientRole or parent::cda:guardian">
          <use value="home" />
        </xsl:when>
        <xsl:otherwise>
          <use value="work" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:if>
  </xsl:template>
  <!-- TEMPLATE:addr -->
  <xsl:template match="cda:addr[not(@nullFlavor)]">
    <xsl:param name="pElementName">address</xsl:param>
    <xsl:param name="pExtraText" />
    <xsl:variable name="addr-string">
      <xsl:for-each select="text() | cda:*">
        <xsl:value-of select="normalize-space(.)" />
      </xsl:for-each>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="string-length($addr-string) > 0 or string-length($pExtraText) > 0">
        <xsl:element name="{$pElementName}">
          <xsl:call-template name="address-use-and-type" />
          <xsl:if test="string-length($pExtraText)">
            <text value="{normalize-space($pExtraText)}" />
          </xsl:if>
          <xsl:for-each select="cda:streetAddressLine[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <line value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:streetAddressLine[@nullFlavor]">
            <line>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </line>
          </xsl:for-each>
          <xsl:for-each select="cda:city[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <city value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:city[@nullFlavor]">
            <city>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </city>
          </xsl:for-each>
          <xsl:for-each select="cda:county[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <!-- SG: Updating this from county to district - no county in FHIR -->
              <district value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:county[@nullFlavor]">
            <district>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </district>
          </xsl:for-each>
          <xsl:for-each select="cda:state[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <state value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:state[@nullFlavor]">
            <state>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </state>
          </xsl:for-each>
          <xsl:for-each select="cda:postalCode[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <postalCode value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:postalCode[@nullFlavor]">
            <postalCode>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </postalCode>
          </xsl:for-each>
          <xsl:for-each select="cda:country[not(@nullFlavor)]">
            <xsl:if test="string-length(.) &gt; 0">
              <country value="{normalize-space(.)}" />
            </xsl:if>
          </xsl:for-each>
          <xsl:for-each select="cda:country[@nullFlavor]">
            <country>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </country>
          </xsl:for-each>
          <xsl:apply-templates select="cda:useablePeriod" />
        </xsl:element>
      </xsl:when>
      <xsl:when test="cda:streetAddressLine[@nullFlavor] | cda:city[@nullFlavor] | cda:county[@nullFlavor] | cda:state[@nullFlavor] | cda:postalCode[@nullFlavor] | country[@nullFlavor]">
        <xsl:element name="{$pElementName}">
          <xsl:call-template name="address-use-and-type" />
          <xsl:for-each select="cda:streetAddressLine[@nullFlavor]">
            <line>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </line>
          </xsl:for-each>
          <xsl:for-each select="cda:city[@nullFlavor]">
            <city>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </city>
          </xsl:for-each>
          <xsl:for-each select="cda:county[@nullFlavor]">
            <district>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </district>
          </xsl:for-each>
          <xsl:for-each select="cda:state[@nullFlavor]">
            <state>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </state>
          </xsl:for-each>
          <xsl:for-each select="cda:postalCode[@nullFlavor]">
            <postalCode>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </postalCode>
          </xsl:for-each>
          <xsl:for-each select="cda:country[@nullFlavor]">
            <country>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </country>
          </xsl:for-each>
          <xsl:apply-templates select="cda:useablePeriod" />
        </xsl:element>
      </xsl:when>
    </xsl:choose>
  </xsl:template>
  <!-- TEMPLATE:addr -->
  <!--<xsl:template
    match="cda:addr[@nullFlavor] | cda:addr[cda:streetAddressLine[@nullFlavor]] | cda:addr[cda:city[@nullFlavor]] | cda:addr[cda:county[@nullFlavor]] | cda:addr[cda:state[@nullFlavor]] | cda:addr[cda:postalCode[@nullFlavor]] | cda:addr[country[@nullFlavor]]">-->
  <xsl:template match="cda:addr[@nullFlavor]">
    <xsl:param name="pElementName">address</xsl:param>
    <xsl:element name="{$pElementName}">
      <xsl:call-template name="address-use-and-type" />
      <xsl:choose>
        <xsl:when test="@nullFlavor">
          <!-- 20260804 Claude (CDAFHIR-046): was select="." - the ELEMENT - but the only template in this
               mode matches @nullFlavor, an ATTRIBUTE (c-to-fhir-utility.xslt ~840). Nothing matched, so the
               built-in rule recursed into the children of an empty <addr nullFlavor="NI"/> and produced
               nothing, leaving a bare <address/>: an ele-1 violation, 20 instances across 5 corpus documents
               (RR agency Organizations and Patient.contact). Every one of the other data-absent-reason-extension
               call sites in the codebase selects @nullFlavor - this was the only one selecting the element,
               which is why the sibling <telecom nullFlavor="NI"/> always behaved correctly. -->
          <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:for-each select="cda:streetAddressLine[@nullFlavor]">
            <line>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </line>
          </xsl:for-each>
          <xsl:for-each select="cda:city[@nullFlavor]">
            <city>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </city>
          </xsl:for-each>
          <xsl:for-each select="cda:county[@nullFlavor]">
            <district>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </district>
          </xsl:for-each>
          <xsl:for-each select="cda:state[@nullFlavor]">
            <state>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </state>
          </xsl:for-each>
          <xsl:for-each select="cda:postalCode[@nullFlavor]">
            <postalCode>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </postalCode>
          </xsl:for-each>
          <xsl:for-each select="cda:country[@nullFlavor]">
            <country>
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </country>
          </xsl:for-each>
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="cda:useablePeriod" />
    </xsl:element>
  </xsl:template>
  <!-- TEMPLATE: id, setId -->
  <xsl:template match="cda:id | cda:setId">
    <xsl:param name="pElementName">identifier</xsl:param>
    <xsl:param name="pAssigningAuthorityName" select="@assigningAuthorityName" />
    <xsl:variable name="oid" select="@root" />
    <xsl:variable name="value">
      <xsl:choose>
        <xsl:when test="$oid = '2.16.840.1.113883.4.873'">
          <xsl:call-template name="get-substring-after-last">
            <xsl:with-param name="pString" select="@extension" />
            <xsl:with-param name="pDelimiter" select="'/'" />
          </xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
          <!-- 20260804 Claude (CDAFHIR-002): was lower-case(@extension). Identifier.value is the
               identifier as the issuing system assigned it, and identifiers exist to match records
               across systems - case-folding one produces a different identifier. 73 of the 697
               id/@extension values in the corpus were being altered, across 15 documents: MRN-00884455,
               UT-GC-500, the ICD-10 codes Z22/Z220, and - decisively - the Cerner document's
               resource-relative references (Encounter/128252182/_history/4, plus a full URL containing
               .../Condition/p96562399/...), where FHIR resource type names are case-SENSITIVE, so the
               folded output was not merely altered but wrong.

               Almost certainly unintended rather than a mapping decision: it arrives in 879dd18
               ("Sprint 4 Re-factor and clean up code"), and the two OTHER lower-case() calls in this
               template are correct - @root in the urn:uuid branch (UUIDs are canonically lowercase per
               RFC 4122) and $root-uri on system (URI scheme and authority are case-insensitive). Those
               stay. This reads as that normalisation extended one field too far; note the
               2.16.840.1.113883.4.873 branch immediately above already declines to fold, so the
               template contained its own precedent.

               Delta-validated before committing: the three most-affected corpus documents produced 77
               validator errors before and 77 after - zero new, zero eliminated, identical issue
               identities. Identifier.value is a plain string with no invariant, binding or regex, so
               the eCR IG has no opinion either way. This is a data-fidelity fix, not a conformance
               one, and was made on that basis. -->
          <xsl:value-of select="@extension" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="root-uri">
      <xsl:choose>
        <!-- SG 20231115: Updating the below based on the rules here: 
             https://build.fhir.org/ig/HL7/ccda-on-fhir/mappingGuidance.html 
             (see: CDA id → FHIR Identifier with Example Mapping) Case: "Root = URI OID, Value = URL"-->
        <!-- SG 20260629: There is an (invalid) case where 2.16.840.1.113883.4.873 is being sent and the @extension is not a url
             add code to deal with this-->
        <xsl:when test="$oid = '2.16.840.1.113883.4.873' and contains(@extension, '/')">
          <xsl:value-of select="substring-before(@extension, concat('/', $value))" />
        </xsl:when>
        <xsl:when test="key('oid-uri-mapping-key', $oid)">
          <xsl:value-of select="key('oid-uri-mapping-key', $oid)[1]/@uri" />
        </xsl:when>
        <!--<xsl:when test="$oid-uri-mapping/map[@oid = $oid]">
                    <xsl:value-of select="$oid-uri-mapping/map[@oid = $oid][1]/@uri" />
                </xsl:when>-->
        <xsl:when test="contains(@root, '.')">
          <xsl:text>urn:oid:</xsl:text>
          <xsl:value-of select="@root" />
        </xsl:when>
        <xsl:when test="not(@root) and not(@extension) and @nullFlavor" />
        <xsl:otherwise>
          <xsl:text>urn:uuid:</xsl:text>
          <xsl:value-of select="lower-case(@root)" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="string-length($root-uri) > 0 and @nullFlavor">
        <xsl:element name="{$pElementName}">
          <system value="{lower-case($root-uri)}" />
          <value>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </value>
        </xsl:element>
      </xsl:when>
      <xsl:when test="@nullFlavor">
        <xsl:element name="{$pElementName}">
          <system>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </system>
          <value>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </value>
        </xsl:element>
      </xsl:when>
      <!-- Check assigningAuthorityName first -->
      <xsl:when test="@root and @extension and string-length($pAssigningAuthorityName) > 0">
        <xsl:element name="{$pElementName}">
          <system value="{lower-case($root-uri)}" />
          <value value="{$value}" />
          <assigner>
            <display value="{$pAssigningAuthorityName}" />
          </assigner>
        </xsl:element>
      </xsl:when>
      <!-- 20260423 SG: Added case where there is only a root and assigningAuthorityName -->
      <xsl:when test="@root and not(@extension) and string-length($pAssigningAuthorityName) > 0">
        <xsl:element name="{$pElementName}">
          <system value="urn:ietf:rfc:3986" />
          <value value="{$root-uri}" />
          <assigner>
            <display value="{$pAssigningAuthorityName}" />
          </assigner>
        </xsl:element>
      </xsl:when>
      <!-- If no assigningAuthorityName -->
      <xsl:when test="@root and @extension">
        <xsl:element name="{$pElementName}">
          <system value="{lower-case($root-uri)}" />
          <value value="{$value}" />
        </xsl:element>
      </xsl:when>
      <xsl:when test="@root and not(@extension)">
        <xsl:element name="{$pElementName}">
          <system value="urn:ietf:rfc:3986" />
          <value value="{$root-uri}" />
        </xsl:element>
      </xsl:when>
      <xsl:when test="@extension and not(@root)">
        <xsl:element name="{$pElementName}">
          <value value="{$value}" />
        </xsl:element>
      </xsl:when>
    </xsl:choose>
  </xsl:template>
  <!-- TEMPLATE: All different kinds of code
    cda:raceCode, sdtc:raceCode are used in mode extension-raceCode, which calls this template 
     Param: pElementName - defaults to CodeableConcept - name of outer element
     Param: pIncludeCoding - defaults to true whether or not to include a coding element as the inner element 
  -->
  <xsl:template
    match="cda:code | cda:confidentialityCode | cda:maritalStatusCode | cda:routeCode | cda:raceCode | sdtc:raceCode | cda:ethnicGroupCode | cda:religiousAffiliationCode | cda:targetSiteCode | cda:priorityCode | cda:translation | cda:methodCode | cda:approachSiteCode | sdtc:functionCode | cda:functionCode | cda:dischargeDispositionCode | sdtc:dischargeDispositionCode | cda:softwareName">
    <xsl:param name="pElementName" select="'CodeableConcept'" />
    <xsl:param name="pIncludeCoding" select="true()" />
    <xsl:param name="pRequireDataAbsentReason" select="false()" />
    <xsl:call-template name="newCreateCodableConcept">
      <xsl:with-param name="pElementName" select="$pElementName" />
      <xsl:with-param name="pIncludeCoding" select="$pIncludeCoding" />
      <xsl:with-param name="pRequireDataAbsentReason" select="$pRequireDataAbsentReason" />
    </xsl:call-template>
  </xsl:template>
  <!-- TEMPLATE (named):newCreateCodeableConcept - creates a codeableConcept element-->
  <xsl:template name="newCreateCodableConcept">
    <xsl:param name="pElementName" />
    <xsl:param name="pIncludeCoding" select="true()" />
    <xsl:param name="includeTranslations" select="true()" />
    <xsl:param name="pRequireDataAbsentReason" select="false()" />
    <!--<xsl:variable name="originalTextReference">
            <xsl:value-of select="substring(cda:originalText/cda:reference/@value, 2)" />
        </xsl:variable>-->
    <xsl:variable name="originalText">
      <xsl:choose>
        <xsl:when test="cda:originalText/cda:reference">
          <xsl:call-template name="get-reference-text">
            <xsl:with-param name="pTextElement" select="cda:originalText" />
          </xsl:call-template>
        </xsl:when>
        <xsl:when test="cda:originalText">
          <xsl:value-of select="cda:originalText" />
        </xsl:when>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="isValue" select="false()" />
    <xsl:variable name="vCode" select="@code" />
    <!-- 20261212 Claude (SG decision 2026-12-12, option 2): a display an eCR profile fixes by pattern (rows marked
         profileFixed in code-display-mapping.xml, matched on code and code system) is written even when the
         source sent no displayName. The mapping used to be reached only through @displayName, so a code sent
         without one (C-CDA allows that) got no display and failed the profile's pattern. -->
    <xsl:variable name="vCodeSystem" select="@codeSystem" />
    <xsl:variable name="vProfileFixedDisplay" select="($code-display-mapping/map[@profileFixed = 'true'][@code = $vCode][@oid = $vCodeSystem]/@display)[1]" />
    <xsl:variable name="display">
      <xsl:choose>
        <xsl:when test="$vProfileFixedDisplay">
          <xsl:value-of select="$vProfileFixedDisplay" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="@displayName" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="content">
      <xsl:call-template name="createCodeableConceptContent">
        <xsl:with-param name="codeSystem" select="@codeSystem" />
        <xsl:with-param name="code" select="@code" />
        <xsl:with-param name="displayName" select="$display" />
        <xsl:with-param name="isValue" select="$isValue" />
        <!--                <xsl:with-param name="pNullFlavor" select="$vNullFlavor" />-->
        <xsl:with-param name="pRequireDataAbsentReason" select="$pRequireDataAbsentReason" />
      </xsl:call-template>
    </xsl:variable>
    <xsl:variable name="translations">
      <xsl:for-each select="cda:translation | cda:code">
        <xsl:variable name="vTranslationCode" select="@code" />
        <xsl:variable name="vTranslationDisplay">
          <xsl:choose>
            <xsl:when test="$code-display-mapping/map[@code = $vTranslationCode]">
              <xsl:value-of select="$code-display-mapping/map[@code = $vTranslationCode]/@display" />
            </xsl:when>
            <xsl:when test="@displayName">
              <xsl:value-of select="normalize-space(@displayName)" />
            </xsl:when>
            <xsl:otherwise>
              <xsl:value-of select="normalize-space(cda:originalText)" />
            </xsl:otherwise>
          </xsl:choose>
        </xsl:variable>
        <!--<xsl:variable name="vNullFlavorInTranslation">
                    <xsl:choose>
                        <xsl:when test="not(@nullFlavor) and not(@code) and not(@codeSystem)">NI</xsl:when>
                        <xsl:otherwise>
                            <xsl:value-of select="@nullFlavor" />
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:variable>-->
        <xsl:variable name="this-translation">
          <xsl:call-template name="createCodeableConceptContent">
            <xsl:with-param name="codeSystem" select="@codeSystem" />
            <xsl:with-param name="code" select="@code" />
            <xsl:with-param name="displayName" select="$vTranslationDisplay" />
            <xsl:with-param name="isValue" select="$isValue" />
            <!--                        <xsl:with-param name="pNullFlavor" select="$vNullFlavorInTranslation" />-->
            <xsl:with-param name="pRequireDataAbsentReason" />
          </xsl:call-template>
        </xsl:variable>
        <!-- 20261211 Claude (SG decision 2026-12-11): a translation that gives only a data-absent-reason
             (a null-flavored translation with no code, such as <translation nullFlavor="OTH"/>) is not
             carried. It says nothing about the concept, and as a coding beside a coded one it made
             tx.fhir.org fail the CodeableConcept, like the null-flavored code handled below. -->
        <xsl:choose>
          <xsl:when test="exists($this-translation/fhir:extension) and empty($this-translation/*[not(self::fhir:extension)])" />
          <xsl:when test="$pIncludeCoding = true()">
            <coding>
              <xsl:copy-of select="$this-translation" />
            </coding>
          </xsl:when>
          <xsl:otherwise>
            <xsl:copy-of select="$this-translation" />
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
    </xsl:variable>
    <!-- 20261211 Claude (SG decision 2026-12-11, option 1): when the code itself gives only a
         data-absent-reason (a null-flavored code, such as nullFlavor="OTH") and one of its translations
         carries a code, the coding for the code itself is left out and the translations are the only
         codings. The translation already says what the concept is. The extra coding made tx.fhir.org
         fail the whole CodeableConcept ("Invalid JSON"), which in turn failed profile slices that depend
         on it (seen on Immunization.vaccineCode in a production eICR). A null-flavored code with no
         coded translation keeps its data-absent-reason coding as before. -->
    <xsl:variable name="vContentIsAbsentReasonOnly" as="xs:boolean" select="exists($content/fhir:extension) and empty($content/*[not(self::fhir:extension)])" />
    <xsl:variable name="vTranslationHasCode" as="xs:boolean" select="$includeTranslations and exists((cda:translation | cda:code)[normalize-space(@code)])" />
    <xsl:element name="{$pElementName}">
      <xsl:choose>
        <xsl:when test="$pIncludeCoding = true()">
          <xsl:if test="not($vContentIsAbsentReasonOnly and $vTranslationHasCode)">
            <coding>
              <xsl:copy-of select="$content" />
            </coding>
          </xsl:if>
          <xsl:if test="$includeTranslations">
            <xsl:copy-of select="$translations" />
          </xsl:if>
          <xsl:if test="string-length($originalText) &gt; 0 and normalize-space($originalText) != ''">
            <xsl:element name="text">
              <xsl:attribute name="value">
                <xsl:value-of select="normalize-space($originalText)" />
              </xsl:attribute>
            </xsl:element>
          </xsl:if>
        </xsl:when>
        <xsl:otherwise>
          <xsl:copy-of select="$content" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:element>
  </xsl:template>
  <xsl:template name="createCodeableConcept">
    <xsl:param name="pSystem" />
    <xsl:param name="pCode" />
    <xsl:param name="pDisplay" />
    <xsl:param name="pText" />
    <xsl:param name="pInnerElement" select="'coding'" />
    <xsl:param name="pOuterElement" select="'CodeableConcept'" />
    <xsl:element name="{$pOuterElement}">
      <xsl:call-template name="createCoding">
        <xsl:with-param name="pSystem" select="$pSystem" />
        <xsl:with-param name="pCode" select="$pCode" />
        <xsl:with-param name="pDisplay" select="$pDisplay" />
        <xsl:with-param name="pElement" select="$pInnerElement" />
      </xsl:call-template>
      <xsl:if test="$pText">
        <text>
          <xsl:value-of select="$pText" />
        </text>
      </xsl:if>
    </xsl:element>
  </xsl:template>
  <xsl:template name="createCoding">
    <xsl:param name="pSystem" />
    <xsl:param name="pCode" />
    <xsl:param name="pDisplay" />
    <xsl:param name="pElement" />
    <xsl:element name="{$pElement}">
      <system>
        <xsl:attribute name="value" select="$pSystem" />
      </system>
      <code>
        <xsl:attribute name="value" select="$pCode" />
      </code>
      <display>
        <xsl:attribute name="value" select="$pDisplay" />
      </display>
    </xsl:element>
  </xsl:template>
  <xsl:template name="createCodeableConceptContent">
    <xsl:param name="codeSystem" />
    <xsl:param name="code" />
    <xsl:param name="displayName" />
    <xsl:param name="isValue" select="false()" />
    <!--        <xsl:param name="pNullFlavor" />-->
    <xsl:param name="pRequireDataAbsentReason" select="false()" />
    <xsl:choose>
      <xsl:when test="($pRequireDataAbsentReason and not($code) and not($codeSystem)) or (@nullFlavor and (not($code) or not($codeSystem)))">
        <xsl:choose>
          <xsl:when test="not(@nullFlavor)">
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </xsl:otherwise>
        </xsl:choose>
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="codeOrValueElementName">
          <xsl:choose>
            <xsl:when test="not($isValue)">code</xsl:when>
            <xsl:otherwise>value</xsl:otherwise>
          </xsl:choose>
        </xsl:variable>
        <xsl:if test="$codeSystem">
          <system>
            <xsl:attribute name="value">
              <xsl:call-template name="convertOID">
                <xsl:with-param name="oid" select="$codeSystem" />
              </xsl:call-template>
            </xsl:attribute>
          </system>
        </xsl:if>
        <!-- 20260804 Claude (CDAFHIR-047): normalise the code on the way out. The FHIR code primitive regex
             is [^\s]+(\s[^\s]+)*, so leading/trailing whitespace is invalid - and a source @code of "94310-0 "
             (a real trailing space in 20260424-Flu/CDA_eICR.xml, which spells the same LOINC correctly twice
             elsewhere) was passed straight through. This is the chokepoint that every cda:code,
             cda:value[@xsi:type='CD'] and translation flows through, so normalising here covers the pipeline;
             the hand-rolled coding sites that bypass it are listed in the codebase notes. The emptiness test
             moves to normalize-space() at the same time: a code of " " used to be truthy and emitted a
             primitive that was empty once normalised. Consistent with this file's existing habit of
             normalising on output (displayName, originalText, names, addresses) rather than pre-scrubbing. -->
        <xsl:if test="normalize-space($code) != ''">
          <xsl:element name="{$codeOrValueElementName}">
            <xsl:attribute name="value">
              <xsl:value-of select="normalize-space($code)" />
            </xsl:attribute>
          </xsl:element>
        </xsl:if>
        <xsl:if test="string-length($displayName) > 0">
          <display>
            <xsl:attribute name="value">
              <xsl:value-of select="$displayName" />
            </xsl:attribute>
          </display>
        </xsl:if>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="cda:administrativeGenderCode">
    <xsl:param name="pElementName">gender</xsl:param>
    <xsl:variable name="cda-gender" select="@code" />
    <xsl:element name="{$pElementName}">
      <xsl:choose>
        <xsl:when test="$cda-gender = 'M'">
          <xsl:attribute name="value">male</xsl:attribute>
        </xsl:when>
        <xsl:when test="$cda-gender = 'F'">
          <xsl:attribute name="value">female</xsl:attribute>
        </xsl:when>
        <xsl:when test="$cda-gender = 'UN'">
          <xsl:attribute name="value">other</xsl:attribute>
        </xsl:when>
        <xsl:otherwise>
          <xsl:attribute name="value">unknown</xsl:attribute>
        </xsl:otherwise>
      </xsl:choose>
    </xsl:element>
  </xsl:template>
  <xsl:template match="cda:interpretationCode">
    <xsl:call-template name="newCreateCodableConcept">
      <xsl:with-param name="pElementName" select="'interpretation'" />
    </xsl:call-template>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'TS']">
    <xsl:param name="pElementName" select="'valueDateTime'" />
    <xsl:if test="@value">
      <xsl:element name="{$pElementName}">
        <xsl:attribute name="value">
          <xsl:value-of select="lcg:cdaTS2date(@value)" />
        </xsl:attribute>
      </xsl:element>
    </xsl:if>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'BL']">
    <xsl:param name="pElementName" select="'valueBoolean'" />
    <xsl:if test="@value">
      <xsl:element name="{$pElementName}">
        <xsl:attribute name="value">
          <xsl:value-of select="@value" />
        </xsl:attribute>
      </xsl:element>
    </xsl:if>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'ST' or @xsi:type = 'ED']">
    <xsl:param name="pElementName" select="'valueString'" />
    <xsl:variable name="content">
      <xsl:choose>
        <xsl:when test="@nullFlavor">
          <xsl:value-of select="@nullFlavor" />
        </xsl:when>
        <xsl:when test="cda:reference">
          <xsl:call-template name="get-reference-text">
            <xsl:with-param name="pTextElement" select="." />
          </xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="." />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:if test="normalize-space($content)">
      <xsl:element name="{$pElementName}">
        <xsl:attribute name="value">
          <xsl:value-of select="$content" />
        </xsl:attribute>
      </xsl:element>
    </xsl:if>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'INT'] | cda:sequenceNumber">
    <xsl:param name="pElementName" select="'valueInteger'" />
    <xsl:if test="@value">
      <xsl:element name="{$pElementName}">
        <xsl:attribute name="value">
          <xsl:value-of select="@value" />
        </xsl:attribute>
      </xsl:element>
    </xsl:if>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'PQ'][not(@nullFlavor)]">
    <xsl:param name="pElementName" select="'valueQuantity'" />
    <xsl:param name="pVitalSign" select="false()" />
    <!-- Make sure units are correct -->
    <xsl:variable name="vUnit">
      <xsl:choose>
        <xsl:when test="$pVitalSign = true()">
          <xsl:choose>
            <xsl:when test="@unit = '[in_us]'">[in_i]</xsl:when>
            <xsl:otherwise>
              <xsl:value-of select="@unit" />
            </xsl:otherwise>
          </xsl:choose>
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="@unit" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:element name="{$pElementName}">
      <xsl:if test="@value">
        <value value="{lcg:fhirDecimal(@value)}" />
      </xsl:if>
      <xsl:if test="@unit">
        <unit>
          <xsl:attribute name="value">
            <xsl:value-of select="$vUnit" />
          </xsl:attribute>
        </unit>
      </xsl:if>
      <!-- If this is a vital sign need system and unit-->
      <xsl:if test="$pVitalSign = true()">
        <system value="http://unitsofmeasure.org" />
        <code>
          <xsl:attribute name="value">
            <xsl:value-of select="$vUnit" />
          </xsl:attribute>
        </code>
      </xsl:if>
    </xsl:element>
  </xsl:template>
  <xsl:template match="cda:value[@xsi:type = 'REAL'][not(@nullFlavor)]">
    <xsl:param name="pElementName" select="'valueQuantity'" />
    <xsl:if test="@value">
    <xsl:element name="{$pElementName}">
      <value>
        <xsl:attribute name="value">
          <xsl:call-template name="add-leading-zero-to-real">
            <xsl:with-param name="pValue" select="@value" />
          </xsl:call-template>
        </xsl:attribute>
      </value>
      <!--<xsl:choose>
                <xsl:when test="@value and starts-with(@value, '.')">
                    <value>
                        <xsl:attribute name="value">
                            <xsl:value-of select="concat('0', @value)" />
                        </xsl:attribute>
                    </value>
                </xsl:when>
                <xsl:when test="@value">
                    <value>
                        <xsl:attribute name="value">
                            <xsl:value-of select="@value" />
                        </xsl:attribute>
                    </value>
                </xsl:when>
            </xsl:choose>-->
    </xsl:element>
    </xsl:if>
  </xsl:template>
  <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B17): CO (coded ordinal) and CV (coded value)
       added. They are coded types with the same attributes as CD/CE, but matched no template, so a result
       typed CO or CV (for example Positive / Negative) produced no value at all. -->
  <xsl:template match="cda:value[@xsi:type = 'CD' or @xsi:type = 'CE' or @xsi:type = 'CO' or @xsi:type = 'CV']">
    <xsl:param name="pElementName" select="'valueCodeableConcept'" />
    <xsl:param name="pIncludeCoding" select="true()" />
    <xsl:call-template name="newCreateCodableConcept">
      <xsl:with-param name="pElementName" select="$pElementName" />
      <xsl:with-param name="pIncludeCoding" select="$pIncludeCoding" />
    </xsl:call-template>
  </xsl:template>
  <!--<xsl:template match="cda:value[@xsi:type = 'IVL_REAL']">
        <valueRange>
            <xsl:apply-templates select="cda:low" mode="range" />
            <xsl:apply-templates select="cda:high" mode="range" />
        </valueRange>
    </xsl:template>-->
  <xsl:template match="cda:high | cda:low" mode="range">
    <xsl:variable name="pElementName" select="local-name()" />
    <xsl:element name="{$pElementName}">
      <xsl:choose>
        <xsl:when test="@value">
          <value>
            <xsl:attribute name="value">
              <xsl:call-template name="add-leading-zero-to-real">
                <xsl:with-param name="pValue" select="@value" />
              </xsl:call-template>
              <!--<xsl:value-of select="@value" />-->
            </xsl:attribute>
          </value>
        </xsl:when>
        <xsl:when test="cda:translation/@value">
          <value>
            <xsl:attribute name="value">
              <xsl:call-template name="add-leading-zero-to-real">
                <xsl:with-param name="pValue" select="cda:translation/@value" />
              </xsl:call-template>
              <!--<xsl:value-of select="cda:translation/@value" />-->
            </xsl:attribute>
          </value>
        </xsl:when>
        <xsl:when test="@nullFlavor">
          <value>
            <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
          </value>
        </xsl:when>
      </xsl:choose>
      <xsl:if test="@unit">
        <unit>
          <xsl:attribute name="value">
            <xsl:value-of select="@unit" />
          </xsl:attribute>
        </unit>
      </xsl:if>
    </xsl:element>
  </xsl:template>
  <!-- 20261124 Claude (RT-B17): a ratio value (RTO_PQ_PQ, RTO_INT_INT, ...), for example a titre 1:128, matched no
       template and produced no value. Now valueRatio: numerator and denominator each carry value and, when the
       CDA has one, unit (as the PQ template above does). A null-flavored or incomplete ratio is left to the
       caller's nullFlavor handling and produces nothing here. -->
  <xsl:template match="cda:value[starts-with(@xsi:type, 'RTO')][not(@nullFlavor)][cda:numerator/@value and cda:denominator/@value]">
    <xsl:param name="pElementName" select="'valueRatio'" />
    <xsl:element name="{$pElementName}">
      <xsl:for-each select="cda:numerator | cda:denominator">
        <xsl:element name="{local-name()}">
          <value>
            <xsl:attribute name="value">
              <xsl:call-template name="add-leading-zero-to-real">
                <xsl:with-param name="pValue" select="@value" />
              </xsl:call-template>
            </xsl:attribute>
          </value>
          <xsl:if test="@unit">
            <unit value="{@unit}" />
          </xsl:if>
        </xsl:element>
      </xsl:for-each>
    </xsl:element>
  </xsl:template>
  <!-- 20261124 Claude (RT-B17): IVL_INT added; an integer range matched no template and produced no value. -->
  <xsl:template match="cda:value[@xsi:type = 'IVL_REAL'] | cda:value[@xsi:type = 'IVL_PQ'] | cda:value[@xsi:type = 'IVL_INT']">
    <xsl:param name="pElementName" select="'valueRange'" />
    <xsl:element name="{$pElementName}">
      <xsl:choose>
        <xsl:when test="cda:low/@nullFlavor and (cda:high/@value or cda:high/cda:translation/@value)" />
        <xsl:otherwise>
          <xsl:apply-templates select="cda:low" mode="range" />
        </xsl:otherwise>
      </xsl:choose>
      <xsl:choose>
        <xsl:when test="cda:high/@nullFlavor and (cda:low/@value or cda:low/cda:translation/@value)" />
        <xsl:otherwise>
          <xsl:apply-templates select="cda:high" mode="range" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:element>
  </xsl:template>
  <!-- 20261124 Claude (SG decisions 2026-11-24, re-trace finding RT-B18):
       - IVL_REAL and IVL_INT ranges give low/high like IVL_PQ (plain numbers, no unit); they used to give
         an empty referenceRange (obs-3 / ele-1).
       - a CD/CE/CO/CV range (for example "Negative") and a PQ, REAL or INT range go to referenceRange.text
         instead of being replaced by "No reference range supplied".
       - that placeholder is now written whenever neither a bound nor a text was produced.
       - the "Unsupported ... type" comment is kept only for types that really are not carried (it was also
         written for ST, whose text is carried).
       observationRange/interpretationCode is still not mapped (SG: leave). -->
  <xsl:template match="cda:observation/cda:referenceRange">
    <!-- Rule: must have at least a low or a high or a text -->
    <referenceRange>
      <xsl:for-each select="cda:observationRange">
        <xsl:for-each select="cda:value">
          <xsl:choose>
            <xsl:when test="@nullFlavor">
              <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
            </xsl:when>
            <xsl:when test="@xsi:type = ('IVL_PQ', 'IVL_REAL', 'IVL_INT')">
              <xsl:choose>
                <xsl:when test="cda:low/@nullFlavor and (cda:high/@value or cda:high/cda:translation/@value)" />
                <xsl:otherwise>
                  <xsl:apply-templates select="cda:low" mode="range" />
                </xsl:otherwise>
              </xsl:choose>
              <xsl:choose>
                <xsl:when test="cda:high/@nullFlavor and (cda:low/@value or cda:low/cda:translation/@value)" />
                <xsl:otherwise>
                  <xsl:apply-templates select="cda:high" mode="range" />
                </xsl:otherwise>
              </xsl:choose>
              <!--<xsl:apply-templates select="." />-->
            </xsl:when>
            <!-- carried as text below -->
            <xsl:when test="@xsi:type = ('ST', 'CD', 'CE', 'CO', 'CV', 'PQ', 'REAL', 'INT')" />
            <xsl:otherwise>
              <xsl:comment>WARNING: Unsupported observation reference range type: <xsl:value-of select="@xsi:type" />
                            </xsl:comment>
            </xsl:otherwise>
          </xsl:choose>
        </xsl:for-each>
        <!-- Put whatever is in text into a variable -->
        <xsl:variable name="vText">
          <xsl:value-of select="cda:text" />
        </xsl:variable>
        <!-- Put whatever is in value with xsi:type = ST into a variable -->
        <xsl:variable name="vValueST">
          <xsl:choose>
            <xsl:when test="cda:value/@xsi:type = 'ST'">
              <xsl:value-of select="cda:value[@xsi:type = 'ST']" />
            </xsl:when>
            <!-- RT-B18: a coded or single-number range, as text -->
            <xsl:when test="cda:value[not(@nullFlavor)]/@xsi:type = ('CD', 'CE', 'CO', 'CV')">
              <xsl:for-each select="cda:value[not(@nullFlavor)][@xsi:type = ('CD', 'CE', 'CO', 'CV')][1]">
                <xsl:value-of select="(normalize-space(cda:originalText)[.], @displayName, @code)[1]" />
              </xsl:for-each>
            </xsl:when>
            <xsl:when test="cda:value[not(@nullFlavor)][@value]/@xsi:type = ('PQ', 'REAL', 'INT')">
              <xsl:for-each select="cda:value[not(@nullFlavor)][@value][@xsi:type = ('PQ', 'REAL', 'INT')][1]">
                <xsl:value-of select="normalize-space(concat(@value, ' ', @unit))" />
              </xsl:for-each>
            </xsl:when>
            <xsl:otherwise />
          </xsl:choose>
        </xsl:variable>
        <!-- If there is no value in either, AND there was no low or high, then put a note into text to pass FHIR validation
                     If there is no value in either, there is no text. 
                     If they are different concatenate, if they are the same just use text -->
        <xsl:choose>
          <xsl:when test="not(cda:value[@xsi:type = ('IVL_PQ', 'IVL_REAL', 'IVL_INT')][cda:low or cda:high]) and not($vText/string()) and not($vValueST/string())">
            <text>
              <xsl:attribute name="value">
                <xsl:value-of select="'No reference range supplied'" />
              </xsl:attribute>
            </text>
          </xsl:when>
          <xsl:when test="not($vText/string()) and not($vValueST/string())" />
          <xsl:when test="not($vText/string())">
            <text>
              <xsl:attribute name="value">
                <xsl:value-of select="$vValueST" />
              </xsl:attribute>
            </text>
          </xsl:when>
          <xsl:when test="not($vValueST/string())">
            <text>
              <xsl:attribute name="value">
                <xsl:value-of select="$vText" />
              </xsl:attribute>
            </text>
          </xsl:when>
          <xsl:when test="$vText = $vValueST">
            <text>
              <xsl:attribute name="value">
                <xsl:value-of select="$vText" />
              </xsl:attribute>
            </text>
          </xsl:when>
          <xsl:otherwise>
            <text>
              <xsl:attribute name="value">
                <xsl:value-of select="concat($vText, '; ', $vValueST)" />
              </xsl:attribute>
            </text>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:for-each>
    </referenceRange>
  </xsl:template>
  <xsl:template name="II2Identifier">
    <xsl:param name="this" />
    <!-- if an II with @root only, then system is IETF, and value is the URI
			if @extension, then system is the @root and value is the @extension
			-->
    <xsl:choose>
      <xsl:when test="$this/@extension">
        <system>
          <xsl:attribute name="value">urn:oid:<xsl:value-of select="$this/@root" /></xsl:attribute>
        </system>
        <value>
          <xsl:attribute name="value">
            <xsl:value-of select="$this/@extension" />
          </xsl:attribute>
        </value>
      </xsl:when>
      <xsl:otherwise>
        <system value="urn:ietf:rfc:3986" />
        <value>
          <xsl:attribute name="value">urn:oid:<xsl:value-of select="$this/@root" /></xsl:attribute>
        </value>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
  <xsl:template match="@displayName">
    <xsl:variable name="vCode">
      <xsl:value-of select="parent::node()/@code" />
    </xsl:variable>
    <xsl:variable name="vDisplay">
      <xsl:choose>
        <!-- code/display mapping checks for FHIR's more stringent display checks - obviously this isn't going to catch everything,
                     but will clean up our testing warnings -->
        <xsl:when test="$code-display-mapping/map[@code = $vCode]">
          <xsl:value-of select="$code-display-mapping/map[@code = $vCode]/@display" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="." />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <xsl:value-of select="$vDisplay" />
  </xsl:template>
</xsl:stylesheet>
