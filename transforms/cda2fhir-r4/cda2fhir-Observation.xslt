<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

  <!-- Note: default bundle-entry observation template is down below so that it can be easily overriden -->
  <!-- RESULT/VITAL-SIGN/FUNCTIONAL-STATUS ORGANIZER/OBSERVATION -->

  <!-- *********************************************************************************************************** 
         Suppress templates in CDA that are extensions or components etc. in FHIR i.e. anything without a bundle entry 
         ***********************************************************************************************************-->

  <!-- NOTE: to suppress templates, add the templateId/@root to the file templates-to-suppress.xml
         these are matched in c-to-fhir-utilty.xlst -->

  <!-- *********************************************************************************************************** 
         Bundle Entry processing 
         ***********************************************************************************************************-->
  <!-- Generic bundle entry creation -->
  <xsl:template match="cda:observation" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author[cda:*[cda:*[not(@nullFlavor)]]] | cda:informant[cda:*[cda:*[not(@nullFlavor)]]]">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:entryRelationship/cda:*" mode="bundle-entry" />
  </xsl:template>

  <!-- C-CDA Result Organizer, C-CDA Vital Signs Organizer, Functional Status Organizer - bundle entry  -->
  <xsl:template match="cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1' or @root = '2.16.840.1.113883.10.20.22.4.26' or @root = '2.16.840.1.113883.10.20.22.4.66']]" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:*[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author[cda:*[cda:*[not(@nullFlavor)]]] | cda:informant[cda:*[cda:*[not(@nullFlavor)]]]">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
    <!-- Don't process diastolic as it needs to be processed together with systolic -->
    <!-- 20261124 Claude (RT-B19): except a diastolic that has no systolic in this organizer -->
    <xsl:apply-templates select="cda:component/cda:*[not(cda:code[@code = '8462-4']) or lcg:bp-diastolic-is-unpaired(.)]" mode="bundle-entry" />

  </xsl:template>

  <!-- C-CDA Caregiver Characteristics - bundle entry-->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.72']]" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:participant[@typeCode = 'IND'][cda:participantRole/@classCode = 'CAREGIVER']" mode="bundle-entry" />
  </xsl:template>

  <!-- (eICR) Travel History -->
  <xsl:template match="cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.1']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:entryRelationship/cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.50']]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:entryRelationship/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.52']]" mode="bundle-entry" />
  </xsl:template>

  <!-- (eICR) Transportation Details Organizer -->
  <xsl:template match="cda:organizer[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.50']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="cda:sequenceNumber[following-sibling::cda:observation/cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.284']" mode="bundle-entry" />

  <!-- (RR) Reportability Response Summary -> RR Summary (Observation) - bundle entry -->
  <xsl:template match="cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.8']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <!-- (RR) Remove Reportability Response Coded Information Organizer wrapper and create bundle-entries for any contained
         Relevant Reportable Condition Observation -->
  <xsl:template match="cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.34']]" mode="bundle-entry">
    <xsl:for-each select="cda:component/cda:*[not(@nullFlavor)]">
      <xsl:apply-templates select="." mode="bundle-entry" />

      <xsl:apply-templates select="cda:author" mode="bundle-entry" />
      <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
      <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

      <xsl:for-each select="cda:author | cda:informant">
        <xsl:apply-templates select="." mode="provenance" />
      </xsl:for-each>
    </xsl:for-each>
  </xsl:template>

  <!-- (RR) Reportability Information Organizer -> RR Reportability Information Observation - bundle entry -->
  <xsl:template match="cda:organizer[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.13']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:component/cda:act" mode="bundle-entry" />
  </xsl:template>

  <!-- (RR) eICR Processing Status -> eICR Processing Status Observation - bundle entry -->
  <xsl:template match="cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.29']" mode="bundle-entry">
    <xsl:apply-templates select="cda:entryRelationship/cda:*" mode="bundle-entry" />
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <!-- Processing Status Reason - entry -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.21']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <!-- ODH Past or Present Job -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.217']" mode="bundle-entry">
    <xsl:apply-templates select="cda:participant" mode="bundle-entry" />
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:subject" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <!-- ODH History of Employment Status Observation -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.212']" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>
  </xsl:template>

  <!-- Exposure/Contact Information Observation - bundle entry-->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.52']]" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:participant[not(@typeCode = 'CSM')]" mode="bundle-entry" />
  </xsl:template>
  <!-- ******************************************************************************************************* -->


  <!-- *********************************************************************************************************** 
         Actual Creation of Bundle Entries
         ***********************************************************************************************************-->
  <!-- (eICR) Transportation Details Organizer -->
  <xsl:template match="cda:organizer[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.50']">
    <Observation>
      <xsl:call-template name="add-meta" />
      <!-- id -->
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/v3-ActClass" />
          <code value="TRNS" />
          <display value="Transportation" />
        </coding>
        <text value="Transportation" />
      </category>

      <code>
        <coding>
          <system value="http://snomed.info/sct" />
          <code value="424483007" />
          <display value="Transportation details (observable entity)" />
        </coding>
      </code>

      <xsl:call-template name="subject-reference" />

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName" select="'effective'" />
      </xsl:apply-templates>

      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>

      <xsl:for-each select="cda:component/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.49']]">
        <component>
          <xsl:apply-templates select="cda:code">
            <xsl:with-param name="pElementName">code</xsl:with-param>
          </xsl:apply-templates>
          <xsl:apply-templates select="cda:value" />
        </component>

      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- C-CDA Result Organizer, C-CDA Vital Signs Organizer, Functional Status Organizer  -->
  <xsl:template match="cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1' or @root = '2.16.840.1.113883.10.20.22.4.26' or @root = '2.16.840.1.113883.10.20.22.4.66']]">
    <xsl:variable name="category">
      <xsl:choose>
        <xsl:when test="cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1']">laboratory</xsl:when>
        <xsl:when test="cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.26']">vital-signs</xsl:when>
        <xsl:when test="cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.66']">activity</xsl:when>
      </xsl:choose>
    </xsl:variable>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <!-- If there is a nested Laboratory Result Status (ID) 2.16.840.1.113883.10.20.22.4.418 use 
                 the value in there to set the status-->
      <xsl:choose>
        <xsl:when test="cda:component/cda:observation/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.418']">
          <xsl:apply-templates select="cda:component/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.418']/cda:value" mode="map-lab-status" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:statusCode" mode="map-result-status" />
        </xsl:otherwise>
      </xsl:choose>
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="{$category}" />
        </coding>
      </category>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName" select="'effective'" />
      </xsl:apply-templates>

      <!-- issued: author -->
      <!-- 20261124 Claude (RT-A2): only when the author time has a time of day; issued is an instant
           and a date alone is not a valid one. The author time is still on the author's Provenance. -->
      <xsl:if test="cda:author[1]/cda:time/@value and contains(lcg:cdaTS2date(cda:author[1]/cda:time/@value), 'T')">
        <issued value="{lcg:cdaTS2date(cda:author[1]/cda:time/@value)}" />
      </xsl:if>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>

      <!-- Specimen Collection Procedure -->
      <xsl:for-each select="cda:component/cda:procedure[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.415']] | cda:component/cda:procedure[cda:code[@code = '17636008']]">
        <specimen>
          <xsl:apply-templates select="." mode="reference" />
        </specimen>
      </xsl:for-each>
      <!-- OIDs below are for C-CDA Result Observation -->
      <xsl:for-each select="cda:component/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.2']]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
      <!-- OIDs below are for C-CDA Vital Sign Observation (everything other than diastolic)-->
      <!-- 20261124 Claude (RT-B19): a diastolic with no systolic is a member in its own right -->
      <xsl:for-each select="cda:component/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.27']][not(cda:code[@code = '8462-4']) or lcg:bp-diastolic-is-unpaired(.)]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
      <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-B10): the members of a C-CDA Functional
           Status Organizer (22.4.66). Its component observations (Functional Status Observation 22.4.67 and
           any other observation that is not a Result or Vital Sign Observation, which the two loops above
           already list) each get a bundle entry from the organizer's bundle-entry template, but the panel
           did not reference them and neither did the section, so they were left unreferenced. Components
           whose template is in templates-to-suppress.xml produce no resource and are skipped. -->
      <!-- 20261212 Claude (SG decision 2026-12-12, option 1): the rule above now holds for every organizer this
           template writes (Result, Vital Signs and Functional Status), not only the Functional Status
           Organizer. A Result Organizer component that is not a Result Observation (for example a sender's
           own template) and an organizer nested in the organizer each get a bundle entry, and nothing
           referenced them. -->
      <xsl:for-each
        select="cda:component/cda:observation[not(cda:templateId[@root = ('2.16.840.1.113883.10.20.22.4.2', '2.16.840.1.113883.10.20.22.4.27')])][not(cda:templateId[key('templates-to-suppress-key', @root)])] | cda:component/cda:organizer[not(cda:templateId[key('templates-to-suppress-key', @root)])]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- C-CDA Result Observation, C-CDA Vital Sign Observation -->
  <!-- 20261124 Claude (RT-B19): also takes a diastolic Vital Sign Observation that has no systolic to pair with -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.2' or @root = '2.16.840.1.113883.10.20.22.4.27']][not(cda:code[@code = '8480-6' or @code = '8462-4']) or lcg:bp-diastolic-is-unpaired(.)]">
    <xsl:variable name="category1">
      <xsl:choose>
        <xsl:when test="cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.2']">laboratory</xsl:when>
        <xsl:when test="cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.27']">vital-signs</xsl:when>
      </xsl:choose>
    </xsl:variable>
    <xsl:variable name="vCode" select="cda:code/@code" />
    <xsl:variable name="category2">
      <!--<xsl:if test="$category1 != 'vital-signs' and $vital-sign-codes/map[@code = $vCode]">
                <xsl:value-of select="'vital-signs'" />
            </xsl:if>-->
      <xsl:if test="$category1 != 'vital-signs' and key('vital-sign-codes-key', $vCode)">
        <xsl:value-of select="'vital-signs'" />
      </xsl:if>
    </xsl:variable>

    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <!-- If there is a nested Laboratory Observation Result Status (ID) 2.16.840.1.113883.10.20.22.4.419 use 
                 the value in there to set the status-->
      <xsl:choose>
        <xsl:when test="cda:entryRelationship/cda:observation/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.419']">
          <xsl:apply-templates select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.419']/cda:value" mode="map-lab-obs-status" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:statusCode" mode="map-result-status" />
        </xsl:otherwise>
      </xsl:choose>
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="{$category1}" />
        </coding>
      </category>
      <xsl:if test="string-length($category2) > 0">
        <category>
          <coding>
            <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
            <code value="{$category2}" />
          </coding>
        </category>
      </xsl:if>
      <!-- FHIR Vital Signs "magic" codes -->
      <!-- TODO: Get rest of the list from here: https://github.com/hapifhir/org.hl7.fhir.core/blob/f2fe93a1d7dfe66d1c70a7ef4379ed511a81e1c7/org.hl7.fhir.validation/src/main/java/org/hl7/fhir/validation/instance/type/ObservationValidator.java -->
      <xsl:variable name="vMagicVitalSignCode">
        <!-- Body weight -->
        <xsl:choose>
          <xsl:when test="cda:code/@code = '3141-9'">29463-7</xsl:when>
        </xsl:choose>
        <!-- Oxygen saturation -->
        <xsl:choose>
          <xsl:when test="cda:code/@code = '2710-2'">2708-6</xsl:when>
        </xsl:choose>
        <!-- Body height -->
        <xsl:choose>
          <xsl:when test="cda:code/@code = '8306-3'">8302-2</xsl:when>
        </xsl:choose>
        <!-- BMI -->
        <xsl:choose>
          <xsl:when test="cda:code/@code = '59574-4'">39156-5</xsl:when>
        </xsl:choose>
        <xsl:choose>
          <xsl:when test="cda:code/@code = '89270-3'">39156-5</xsl:when>
        </xsl:choose>
      </xsl:variable>
      <!-- value -->
      <xsl:choose>
        <xsl:when test="$vMagicVitalSignCode/string()">
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code>
                <xsl:attribute name="value" select="$vMagicVitalSignCode" />
              </code>
            </coding>
            <xsl:apply-templates select="cda:code">
              <xsl:with-param name="pElementName">coding</xsl:with-param>
              <xsl:with-param name="pIncludeCoding" select="false()" />
            </xsl:apply-templates>
          </code>
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:code">
            <xsl:with-param name="pElementName">code</xsl:with-param>
          </xsl:apply-templates>
        </xsl:otherwise>
      </xsl:choose>
      <!-- subject -->
      <xsl:call-template name="subject-reference" />
      <!-- effective[x] -->
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName" select="'effective'" />
      </xsl:apply-templates>
      <!-- issued: author -->
      <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C13): the observation's own first
           author time, as the Result Organizer template does, and under the same RT-A2 rule (only when
           the time has a time of day). The author is not used as performer: the author is whoever
           recorded the result, which is not necessarily who performed it. -->
      <xsl:if test="cda:author[1]/cda:time/@value and contains(lcg:cdaTS2date(cda:author[1]/cda:time/@value), 'T')">
        <issued value="{lcg:cdaTS2date(cda:author[1]/cda:time/@value)}" />
      </xsl:if>
      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- value -->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B17): two cases are now handled before the
           value is handed to the datatype templates.
           (1) A value that is ONLY a nullFlavor (no code, value, text or child content) becomes
               Observation.dataAbsentReason, as the generic observation template already does. Before: a null
               PQ or REAL gave nothing at all, leaving a lab Observation with neither value nor dataAbsentReason
               (us-core-2); a null ST gave valueString holding the nullFlavor code ("UNK"); a null CD gave a
               valueCodeableConcept whose coding held only a data-absent-reason. A null-flavored value that
               still carries content (originalText, translation) goes to the datatype templates as before.
           (2) A value with no xsi:type but with text becomes valueString. The source is invalid (a CDA value
               needs a type), but the text used to fall through the built-in rules and land loose inside the
               Observation element, which is not valid FHIR XML. -->
      <xsl:choose>
        <xsl:when test="cda:value[1][@nullFlavor][not(@code or @value or cda:* or normalize-space(.))]">
          <xsl:apply-templates select="cda:value[1]/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:when test="cda:value[1][not(@xsi:type)][not(@nullFlavor)][not(cda:*)][normalize-space(.)]">
          <valueString value="{normalize-space(cda:value[1])}" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value">
            <xsl:with-param name="pVitalSign" select="cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.27'" />
          </xsl:apply-templates>
        </xsl:otherwise>
      </xsl:choose>
      <!-- interpretation -->
      <xsl:apply-templates select="cda:interpretationCode" />
      <!-- note -->
      <!--            <xsl:if test="cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.64']]/cda:text | cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.202']]/cda:text | cda:text">-->
      <xsl:for-each
        select="cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.64']]/cda:text | cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.202']]/cda:text | cda:text">

        <xsl:variable name="vText">
          <xsl:choose>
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

        <xsl:if test="string-length($vText) > 0">
          <note>
            <text>
              <xsl:attribute name="value" select="$vText" />
            </text>
          </note>
        </xsl:if>
      </xsl:for-each>
      <!--</xsl:if>-->

      <!-- BodySite -->
      <xsl:apply-templates select="cda:targetSiteCode">
        <xsl:with-param name="pElementName" select="'bodySite'" />
      </xsl:apply-templates>

      <!-- method -->
      <xsl:call-template name="observation-method" />

      <!-- referenceRange -->
      <xsl:apply-templates select="cda:referenceRange" />
      <!-- hasMember
           20261212 Claude (SG decision 2026-12-12, option 1): an observation nested in a Result or Vital Sign
           Observation gets a bundle entry (the generic observation bundle-entry template walks every
           entryRelationship) but was not referenced by anything. Same guard as the generic observation's
           hasMember: suppressed and null-flavored children produce no resource. -->
      <xsl:for-each select="cda:entryRelationship/cda:observation[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- C-CDA Vital Sign Observation - specifically blood pressure -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.27']][cda:code[@code = '8480-6']]">
    <Observation>
      <meta>
        <profile value="http://hl7.org/fhir/us/core/StructureDefinition/us-core-blood-pressure" />
      </meta>

      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <!-- category -->
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="vital-signs" />
        </coding>
      </category>
      <!-- code -->
      <code>
        <coding>
          <system value="http://loinc.org" />
          <code value="85354-9" />
          <display value="Blood pressure panel with all children optional" />
        </coding>
        <text value="Blood pressure systolic and diastolic" />
      </code>

      <!-- subject -->
      <xsl:call-template name="subject-reference" />
      <!-- effective[x] -->
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName" select="'effective'" />
      </xsl:apply-templates>
      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>

      <!-- interpretation -->
      <xsl:apply-templates select="cda:interpretationCode" />

      <!-- note -->
      <xsl:if test="cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.64']]/cda:text | cda:text">
        <xsl:for-each select="cda:entryRelationship/cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.64']]/cda:text | cda:text">

          <xsl:variable name="vText">
            <xsl:call-template name="get-reference-text">
              <xsl:with-param name="pTextElement" select="." />
            </xsl:call-template>
          </xsl:variable>

          <xsl:if test="string-length($vText) > 0">
            <note>
              <text>
                <xsl:attribute name="value" select="$vText" />
              </text>
            </note>
          </xsl:if>
        </xsl:for-each>
      </xsl:if>

      <!-- BodySite -->
      <xsl:apply-templates select="cda:targetSiteCode">
        <xsl:with-param name="pElementName" select="'bodySite'" />
      </xsl:apply-templates>

      <!-- method -->
      <xsl:call-template name="observation-method" />

      <!-- referenceRange -->
      <xsl:apply-templates select="cda:referenceRange" />

      <!-- 20261124 Claude (SG decision 2026-11-24, RT-B19): the diastolic is the one paired by order
           within the organizer (lcg:bp-paired-diastolic), not only the component directly after. -->
      <xsl:for-each select="cda:code[@code = '8480-6'], lcg:bp-paired-diastolic(.)/cda:code[@code = '8462-4']">
        <component>
          <xsl:apply-templates select=".">
            <xsl:with-param name="pElementName">code</xsl:with-param>
          </xsl:apply-templates>
          <!--<xsl:choose>
                        <xsl:when test="following-sibling::cda:value[@xsi:type = 'INT']">
                            <!-\- There is no valueInteger in observations. Assume is a scale instead -\->
                            <xsl:apply-templates select="following-sibling::cda:value" mode="scale" />
                        </xsl:when>-->
          <!--                        <xsl:otherwise>-->
          <xsl:apply-templates select="following-sibling::cda:value">
            <xsl:with-param name="pVitalSign" select="true()" />
          </xsl:apply-templates>
          <!--</xsl:otherwise>-->
          <!--</xsl:choose>-->
        </component>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- C-CDA Caregiver Characteristics -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.72']]">
    <xsl:variable name="caregiver" select="cda:participant[@typeCode = 'IND'][cda:participantRole/@classCode = 'CAREGIVER']" />
    <xsl:comment>C-CDACaregiver Characteristics</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C18): focus referenced the
           caregiver participantRole, for which no resource was ever created (dangling reference). The
           caregiver participant is now a RelatedPerson (cda2fhir-RelatedPerson.xslt), whose bundle
           entry sits at the participant's uuid, so that is what focus references. -->
      <xsl:for-each select="$caregiver">
        <focus>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </focus>
      </xsl:for-each>
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:apply-templates select="cda:value" />
    </Observation>
  </xsl:template>

  <!-- (eICR) Travel History -->
  <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.1']]">
    <xsl:comment>Travel History</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <!-- Sending off effectiveTime, will let the utility figure out what type it is -->
      <xsl:apply-templates select="cda:effectiveTime">
        <!-- Will let the utility append the correct DateTime, Period, Timing, or effectiveInstant string onto this -->
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- <xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B14): hasMember for the
           Transportation Details Organizer (15.2.3.50) and Exposure/Contact Information Observation
           (15.2.3.52) nested in this act. us-ph-travel-history has hasMember as must-support with
           exactly these two targets; without it nothing said which trip they belong to. Same selection
           as this act's bundle-entry template, which creates their resources, so every reference
           resolves. hasMember comes before component in FHIR element order. -->
      <xsl:for-each
        select="cda:entryRelationship/cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.50']] | cda:entryRelationship/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.52']]">
        <hasMember>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </hasMember>
      </xsl:for-each>
      <!-- component:travelLocation -->
      <component>
        <xsl:for-each select="cda:participant/cda:participantRole/cda:addr">
          <xsl:apply-templates select="." mode="extension" />
        </xsl:for-each>
        <xsl:call-template name="createCodeableConcept">
          <xsl:with-param name="pCode">LOC</xsl:with-param>
          <xsl:with-param name="pSystem">http://terminology.hl7.org/CodeSystem/v3-ParticipationType</xsl:with-param>
          <xsl:with-param name="pDisplay">Location</xsl:with-param>
          <xsl:with-param name="pInnerElement">coding</xsl:with-param>
          <xsl:with-param name="pOuterElement">code</xsl:with-param>
        </xsl:call-template>

        <xsl:if test="cda:participant/cda:participantRole/cda:code | cda:text">
          <valueCodeableConcept>
            <xsl:for-each select="cda:participant/cda:participantRole/cda:code">
              <xsl:apply-templates select=".">
                <xsl:with-param name="pElementName">coding</xsl:with-param>
                <xsl:with-param name="pIncludeCoding" select="false()" />
              </xsl:apply-templates>
            </xsl:for-each>
            <!-- 20260729 Claude: Fixes - (1) the plain-text branch nested a second <text> element inside the outer
                 <text> (invalid); (2) an unresolvable text reference produced an empty <text/> (invalid) - now omitted;
                 removed unused $vTest variable -->
            <xsl:for-each select="cda:text">
              <xsl:choose>
                <xsl:when test="cda:reference/@value">
                  <xsl:variable name="vRefValue" select="substring-after(cda:reference/@value, '#')" />
                  <xsl:if test="//@ID = $vRefValue">
                    <xsl:variable name="vTextValue">
                      <xsl:apply-templates select="//cda:tr[@ID = $vRefValue]/cda:td" mode="textRefValue" />
                    </xsl:variable>
                    <text value="{normalize-space($vTextValue)}" />
                  </xsl:if>
                </xsl:when>
                <xsl:otherwise>
                  <text value="{normalize-space(.)}" />
                </xsl:otherwise>
              </xsl:choose>
            </xsl:for-each>
          </valueCodeableConcept>
        </xsl:if>
      </component>
      <!-- component:travelPurpose -->
      <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.51']]">
        <component>
          <xsl:apply-templates select="cda:code">
            <xsl:with-param name="pElementName">code</xsl:with-param>
          </xsl:apply-templates>
          <xsl:apply-templates select="cda:value">
            <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
          </xsl:apply-templates>
        </component>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- (eICR) Last Menstrual Period -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.30.3.34']">
    <xsl:comment>Last Menstrual Period</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:comment>Start of last menstrual period</xsl:comment>
      <xsl:apply-templates select="cda:value" />
    </Observation>
  </xsl:template>

  <!-- (eICR) Postpartum Status -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.285']">
    <xsl:comment>Postpartum Status</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />

      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- <xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:comment>Postpartum status</xsl:comment>
      <xsl:apply-templates select="cda:value" />
    </Observation>
  </xsl:template>

  <!-- (eICR) Characteristics of Home Environment -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.109']">
    <xsl:comment>Characteristics of Home Environment</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />

      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:apply-templates select="cda:value" />
    </Observation>
  </xsl:template>

  <!-- Pregnancy Status Observation -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.293' or cda:templateId/@root = '2.16.840.1.113883.10.20.15.3.8']">
    <xsl:comment>Pregnancy Status Observation</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:comment>Pregnancy Status Recorded Date</xsl:comment>
      <xsl:apply-templates select="cda:author/cda:time" mode="extension" />
      <xsl:comment>Pregnancy Status Determination Date</xsl:comment>
      <xsl:apply-templates select="cda:performer/cda:time" mode="extension" />

      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <!-- Updated this to hard coded value - the assertion from CDA isn't used in FHIR -->
      <xsl:call-template name="createCodeableConcept">
        <xsl:with-param name="pSystem" select="'http://loinc.org'" />
        <xsl:with-param name="pCode" select="'82810-3'" />
        <xsl:with-param name="pDisplay" select="'Pregnancy Status'" />
        <xsl:with-param name="pInnerElement" select="'coding'" />
        <xsl:with-param name="pOuterElement" select="'code'" />
      </xsl:call-template>

      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <!-- value is always a code in Pregnancy Status -->
      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- Adding method -->
      <xsl:call-template name="observation-method" />

      <!-- The entryRelationships (other than Pregnancy Outcome) -->
      <!-- 20261125 Claude (RT-B15): 15.3.1 is the older Estimated Date of Delivery template -->
      <xsl:apply-templates select="cda:entryRelationship/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.297' or @root = '2.16.840.1.113883.10.20.22.4.280' or @root = '2.16.840.1.113883.10.20.15.3.1']]" />
    </Observation>
  </xsl:template>

  <!-- (eICR) Estimated Date of Delivery, Estimated Gestational Age of Pregnancy -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.280']]">
    <component>
      <xsl:call-template name="comment-subprofile-name" />
      <!-- This is the extension for date determined -->
      <xsl:apply-templates select="cda:effectiveTime" mode="extension" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName" select="'code'" />
        <xsl:with-param name="pIncludeCoding" select="true()" />
      </xsl:apply-templates>
      <xsl:apply-templates select="cda:value" />
    </component>
  </xsl:template>

  <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-B15): the older Estimated Date of Delivery
       template 2.16.840.1.113883.10.20.15.3.1 (C-CDA R1.1, still an optional child of Pregnancy Observation
       15.3.8 in eICR STU 3.1.1) fell to the generic observation mapping: a separate base Observation that
       nothing linked to the pregnancy. As a child of a pregnancy observation it is now mapped exactly like
       22.4.297: one Estimated Date of Delivery component. Its bundle entry is switched off for that position
       only (template below), so a 15.3.1 observation found anywhere else is still a standalone Observation and
       its date is not dropped. That is why the root is NOT in templates-to-suppress.xml, which is unconditional. -->
  <xsl:template
    match="cda:observation[cda:templateId/@root = ('2.16.840.1.113883.10.20.15.3.8', '2.16.840.1.113883.10.20.22.4.293')]/cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.3.1']"
    mode="bundle-entry" priority="5" />

  <xsl:template
    match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.297']] | cda:observation[cda:templateId/@root = ('2.16.840.1.113883.10.20.15.3.8', '2.16.840.1.113883.10.20.22.4.293')]/cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.3.1']"
    priority="5">
    <component>
      <xsl:call-template name="comment-subprofile-name" />
      <!-- This is the extension for date determined -->
      <xsl:apply-templates select="cda:effectiveTime" mode="extension" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName" select="'code'" />
        <xsl:with-param name="pIncludeCoding" select="true()" />
      </xsl:apply-templates>
      <xsl:choose>
        <xsl:when test="cda:value/@value">
          <valueDateTime value="{lcg:cdaTS2date(cda:value/@value)}" />
        </xsl:when>
        <xsl:otherwise>
          <valueDateTime>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </valueDateTime>
        </xsl:otherwise>
      </xsl:choose>

    </component>
  </xsl:template>

  <!-- Pregnancy Outcome Observation -->
  <xsl:template match="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.284']">
    <xsl:comment>Pregnancy Outcome Observation</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B4): focus references the
           pregnancy observation this outcome sits under. It used to go through resource-reference,
           which collected every element in the document sharing a templateId root with the parent, so
           with two pregnancy observations the reference held both uuids. When the parent is not a
           pregnancy observation (not a conformant shape) no focus is written. -->
      <xsl:variable name="vPregnancyObservation"
        select="parent::cda:entryRelationship/parent::cda:observation[cda:templateId/@root = ('2.16.840.1.113883.10.20.15.3.8', '2.16.840.1.113883.10.20.22.4.293')]" />
      <xsl:choose>
        <xsl:when test="$vPregnancyObservation">
          <xsl:comment>Reference to related Pregnancy Observation</xsl:comment>
          <focus>
            <reference value="urn:uuid:{$vPregnancyObservation/@lcg:uuid}" />
          </focus>
        </xsl:when>
        <xsl:otherwise>
          <xsl:comment>WARNING: Pregnancy Outcome is not inside a Pregnancy Observation, so Observation.focus is not emitted</xsl:comment>
        </xsl:otherwise>
      </xsl:choose>

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:apply-templates select="cda:value" />

      <xsl:if test="parent::*/cda:sequenceNumber">
        <xsl:comment>Birth Order component</xsl:comment>
        <component>
          <xsl:call-template name="createCodeableConcept">
            <xsl:with-param name="pSystem" select="'http://loinc.org'" />
            <xsl:with-param name="pCode" select="'73771-8'" />
            <xsl:with-param name="pDisplay" select="'Birth order'" />
            <xsl:with-param name="pInnerElement" select="'coding'" />
            <xsl:with-param name="pOuterElement" select="'code'" />
          </xsl:call-template>

          <xsl:apply-templates select="parent::*/cda:sequenceNumber" />
        </component>
      </xsl:if>
    </Observation>
  </xsl:template>

  <!-- (RR) Reportability Response Summary -> RR Summary (Observation) -->
  <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.8']]">
    <xsl:comment>RR Summary</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:variable name="vApos">'</xsl:variable>
      <xsl:variable name="vQuot">"</xsl:variable>
      <valueString value="{replace(cda:text/text(),$vQuot,$vApos)}" />
    </Observation>
  </xsl:template>

  <!-- (RR) Remove Reportability Response Coded Information Organizer wrapper -->
  <xsl:template match="cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.34']]" mode="reference">
    <xsl:param name="wrapping-elements" />
    <xsl:for-each select="cda:component/cda:*[not(@nullFlavor)]">
      <xsl:apply-templates select="." mode="reference">
        <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
      </xsl:apply-templates>
    </xsl:for-each>
  </xsl:template>

  <!-- (RR) Relvant Reportable Condition Observation -> RR Relevant Reportable Condition Observation -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.12']">
    <xsl:comment>Relevant Reportable Condition Observation</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- 20260730 Claude: same suppression/nullFlavor guard as the generic observation's hasMember - a
           suppressed child never becomes a resource, so referencing it dangles. -->
      <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- (RR) Reportability Information Organizer -> RR Reportability Information Observation -->
  <xsl:template match="cda:organizer[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.13']">
    <xsl:comment>Reportability Information Observation</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <!-- RR Determination of Reportability -->
      <xsl:for-each select="cda:component/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.19']">
        <xsl:apply-templates select="." mode="extension" />

        <!-- RR Determination of Reportability Reason -->
        <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.26']">
          <xsl:apply-templates select="." mode="extension" />
        </xsl:for-each>

        <!-- RR Determination of Reportability Rule -->
        <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.27']">
          <xsl:apply-templates select="." mode="extension" />
        </xsl:for-each>
      </xsl:for-each>

      <!-- RR External Resources/ RR External Reference -->
      <xsl:for-each select="cda:component/cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.20']">
        <xsl:apply-templates select="." mode="extension" />
      </xsl:for-each>

      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>

      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>


      <!-- Rules Authoring Agency, Routing Entity, Responsible Agency -->
      <xsl:for-each select="cda:participant">
        <xsl:comment>Rules Authoring Agency, Routing Entity, Responsible Agency</xsl:comment>
        <performer>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </performer>
      </xsl:for-each>

      <!-- Reporting Timeframe -->
      <!-- Looks like FHIR mistakenly has this as required so will need to always something here -->
      <xsl:choose>
        <xsl:when test="cda:component/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.14']">
          <xsl:for-each select="cda:component/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.14']">
            <xsl:comment>Reporting Timeframe</xsl:comment>
            <component>
              <xsl:apply-templates select="cda:code">
                <xsl:with-param name="pElementName">code</xsl:with-param>
              </xsl:apply-templates>
              <xsl:apply-templates select="cda:value">
                <xsl:with-param name="pElementName">valueQuantity</xsl:with-param>
              </xsl:apply-templates>
            </component>
          </xsl:for-each>
        </xsl:when>
        <xsl:otherwise>
          <component>
            <code>
              <coding>
                <system value="urn:oid:2.16.840.1.114222.4.5.232" />
                <code value="RR4" />
                <display value="Timeframe to report (urgency)" />
              </coding>
            </code>
            <valueQuantity>
              <value>
                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                  <valueCode value="unknown" />
                </extension>
              </value>
              <unit>
                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                  <valueCode value="unknown" />
                </extension>
              </unit>
            </valueQuantity>
          </component>
        </xsl:otherwise>
      </xsl:choose>
    </Observation>
  </xsl:template>

  <!-- (RR) eICR Processing Status -> eICR Processing Status Observation -->
  <xsl:template match="cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.29']">
    <xsl:comment>(RR) eICR Processing Status -> eICR Processing Status Observation</xsl:comment>
    <Observation>
      <xsl:comment>Processing Status</xsl:comment>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName" select="'code'" />
      </xsl:apply-templates>
      <!-- 20260729 Claude: Fix - no subject was emitted (all other observations reference the patient) -->
      <xsl:call-template name="subject-reference" />
      <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.21']">
        <hasMember>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </hasMember>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- Processing Status Reason -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.21']">
    <xsl:comment>Processing Status Reason</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName" select="'code'" />
      </xsl:apply-templates>
      <!-- 20260729 Claude: Fix - no subject was emitted (all other observations reference the patient) -->
      <xsl:call-template name="subject-reference" />
      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:apply-templates select="cda:value">
        <xsl:with-param name="pElementName" select="'valueCodeableConcept'" />
      </xsl:apply-templates>
      <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.32']">
        <component>
          <xsl:apply-templates select="cda:code">
            <xsl:with-param name="pElementName" select="'code'" />
          </xsl:apply-templates>
          <xsl:apply-templates select="cda:value[@xsi:type = 'ST']">
            <xsl:with-param name="pElementName" select="'valueString'" />
          </xsl:apply-templates>
          <xsl:apply-templates select="cda:value[@xsi:type = 'CD']">
            <xsl:with-param name="pElementName" select="'valueCodeableConcept'" />
          </xsl:apply-templates>
        </component>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- Usual Occupation Observation -> ODH Usual Work -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.221']">
    <xsl:comment>ODH Usual Work</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <!-- This isn't required by the profile, but I think that might be an oversight in the 
            ODH profile so adding it-->
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="social-history" />
          <display value="Social History" />
        </coding>
      </category>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->

      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value" />
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="cda:entryRelationship/cda:*" />
    </Observation>
  </xsl:template>

  <!-- ODH Past or Present Job -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.217']">
    <xsl:comment>ODH Past or Present Job</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:participant[@typeCode = 'IND']" mode="extension" />
      <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-B20): carry the CDA statusCode
           in the profile's odh-isCurrentJob-extension. active = the current job (true), completed =
           a past job (false); any other status, or a null-flavored one, gives no extension.
           Observation.status below stays final: it is the status of the record, not of the job.
           The effectiveTime is deliberately not used to decide this: only the statusCode says
           whether the job is current. -->
      <xsl:choose>
        <xsl:when test="cda:statusCode/@code = 'active'">
          <extension url="http://hl7.org/fhir/us/odh/StructureDefinition/odh-isCurrentJob-extension">
            <valueBoolean value="true" />
          </extension>
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'completed'">
          <extension url="http://hl7.org/fhir/us/odh/StructureDefinition/odh-isCurrentJob-extension">
            <valueBoolean value="false" />
          </extension>
        </xsl:when>
      </xsl:choose>
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <!-- Have to use special processing for the subject here because there could be a relatedPerson subject (goes in focus) -->
      <subject>
        <xsl:choose>
          <xsl:when test="ancestor::cda:section[1]/cda:subject">
            <reference value="urn:uuid:{ancestor::cda:section[1]/cda:subject/@lcg:uuid}" />
          </xsl:when>
          <xsl:otherwise>
            <reference value="urn:uuid:{/cda:ClinicalDocument/cda:recordTarget[1]/@lcg:uuid}" />
          </xsl:otherwise>
        </xsl:choose>
      </subject>

      <!-- focus (relatedPerson) -->
      <xsl:for-each select="cda:subject">
        <focus>
          <xsl:element name="reference">
            <xsl:attribute name="value">urn:uuid:<xsl:value-of select="@lcg:uuid" /></xsl:attribute>
          </xsl:element>
        </focus>
      </xsl:for-each>

      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- <xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->

      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- In CDA the job title goes in text as there is nowhere to store it in the ODH template
           putting it in note in the FHIR profile -->
      <xsl:if test="cda:text">
        <note>
          <text>
            <xsl:attribute name="value" select="cda:text" />
          </text>
        </note>
      </xsl:if>
      <xsl:apply-templates select="cda:entryRelationship/cda:*" />
    </Observation>
  </xsl:template>

  <!-- ODH History of Employment Status Observation -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.212']">
    <xsl:comment>ODH History of Employment Status</xsl:comment>
    <Observation>
      <!-- 20261015 Claude (SG decision 2026-10-15, register B18b): a null-flavored value
           (<value xsi:type="CD" nullFlavor="UNK"/>, seen live in the TN2/TN3 documents and in all
           three Drajer production samples) is translated to Observation.dataAbsentReason by the
           generic mapping below, which is the right thing for an ordinary Observation - but
           odh-EmploymentStatus (hl7.fhir.us.odh 1.1.0) sets dataAbsentReason to max 0, so no
           resource carrying a DAR can ever conform to that profile and the validator reported
           "Observation.dataAbsentReason: max allowed = 0, but found 1" on every such document.
           Per SG: keep the faithful DAR translation and DROP the meta.profile claim, so the
           resource validates as a base Observation, and say so in a comment in the output.
           The Composition's Social History entry slices are all 0..* (eicr-composition 2.1.2),
           so nothing upstream requires an odh-EmploymentStatus entry. A real value is unchanged. -->
      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:comment>
            <xsl:text>INFO: meta.profile (odh-EmploymentStatus) omitted - the CDA value is nullFlavor="</xsl:text>
            <xsl:value-of select="cda:value/@nullFlavor" />
            <xsl:text>", translated to dataAbsentReason, which that profile forbids (max 0)</xsl:text>
          </xsl:comment>
        </xsl:when>
        <xsl:otherwise>
          <xsl:call-template name="add-meta" />
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="social-history" />
          <display value="Social History" />
        </coding>
      </category>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <xsl:choose>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value" />
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="cda:entryRelationship/cda:*" />
    </Observation>
  </xsl:template>

  <!-- ODH Past or Present Industry (component of ODH Past or Present Job)
       ODH Occupational Hazard (component of ODH Past or Present Job)
       ODH Usual Industry  (component of ODH Usual Work)-->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.216' or @root = '2.16.840.1.113883.10.20.22.4.215' or @root = '2.16.840.1.113883.10.20.22.4.219']]">
    <component>
      <xsl:call-template name="comment-subprofile-name" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName" select="'code'" />
        <xsl:with-param name="pIncludeCoding" select="true()" />
      </xsl:apply-templates>
      <xsl:apply-templates select="cda:value" />
    </component>
  </xsl:template>

  <!-- Exposure/Contact Information Observation -> US Public Health Exposure Contact Information -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.3.52']]">
    <xsl:comment>Exposure/Contact Information Observation</xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />

      <xsl:choose>
        <xsl:when test="cda:participant/sdtc:functionCode">
          <xsl:apply-templates select="cda:participant/sdtc:functionCode">
            <xsl:with-param name="pElementName">category</xsl:with-param>
          </xsl:apply-templates>

        </xsl:when>
        <xsl:otherwise>
          <category>
            <coding>
              <system value="http://terminology.hl7.org/CodeSystem/v3-ActClass" />
              <code value="EXPOS" />
              <display value="exposure" />
            </coding>
            <text value="An interaction between entities that provides opportunity for transmission of a physical, chemical, or biological agent from an exposure source entity to an exposure target entity." />
          </category>
        </xsl:otherwise>
      </xsl:choose>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <!-- focus (cda:participant) person, animal, location -->
      <xsl:for-each select="cda:participant[not(@typeCode = 'CSM')]">
        <focus>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </focus>
      </xsl:for-each>
      <xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->

      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B13): the specific exposure or
           contact (CDA value, CONF:4482-999) was never mapped. us-ph-exposure-contact-information
           has value[x] 0..1, must-support, CodeableConcept or string, while the CDA allows 0..*:
           the first usable value is carried (coded -> valueCodeableConcept, text -> valueString)
           and any further one is flagged with a comment, as SG chose. A value that is only a
           nullFlavor is not usable (the element is optional, so nothing is emitted for it). -->
      <xsl:variable name="vExposureValues"
        select="cda:value[@xsi:type = ('CD', 'CE', 'CO', 'CV', 'ST', 'ED')][not(@nullFlavor) or cda:originalText or cda:translation]" />
      <xsl:apply-templates select="$vExposureValues[1]" />
      <xsl:for-each select="$vExposureValues[position() gt 1]">
        <xsl:comment>WARNING: Observation.value[x] holds one value; additional CDA value not carried: <xsl:value-of
            select="normalize-space(string-join((@code, @displayName, cda:originalText, text()), ' '))" /></xsl:comment>
      </xsl:for-each>

      <xsl:for-each select="cda:participant[@typeCode = 'CSM']">
        <component>
          <code>
            <coding>
              <system value="http://terminology.hl7.org/CodeSystem/v3-ParticipationType" />
              <code value="EXPAGNT" />
              <display value="ExposureAgent" />
            </coding>
          </code>
          <xsl:apply-templates select="cda:participantRole/cda:playingEntity/cda:code">
            <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
          </xsl:apply-templates>
        </component>
      </xsl:for-each>
    </Observation>
  </xsl:template>

  <!-- Generic Observation Processing -->
  <xsl:template match="cda:observation" priority="-1">
    <!-- 20260729 Claude: Fix - was cda:templateId/extension (child element, always empty); the extension is an attribute -->
    <xsl:comment>Processing as generic observation: <xsl:value-of select="cda:templateId/@root" />:<xsl:value-of select="cda:templateId/@extension" /></xsl:comment>
    <Observation>
      <xsl:call-template name="add-meta" />
      <!-- identifier -->
      <xsl:apply-templates select="cda:id" />
      <!-- basedOn -->
      <!-- partOf -->
      <!-- status -->
      <status value="final" />
      <!-- category -->
      <xsl:choose>
        <xsl:when test="ancestor::cda:section/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.17']">
          <category>
            <coding>
              <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
              <code value="social-history" />
              <display value="Social History" />
            </coding>
          </category>
        </xsl:when>
      </xsl:choose>
      <!-- code -->
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <!-- sbuject -->
      <!-- focus -->
      <!-- encounter -->
      <xsl:call-template name="subject-reference" />
      <!-- effective -->
      <xsl:choose>
        <!-- MD: need to check the effectiveTime present and has value -->
        <xsl:when test="cda:effectiveTime and not(cda:effectiveTime/@nullFlavor)">
          <xsl:apply-templates select="cda:effectiveTime">
            <xsl:with-param name="pStartElementName">effective</xsl:with-param>
          </xsl:apply-templates>
        </xsl:when>
      </xsl:choose>
      <!-- issued -->
      <xsl:apply-templates select="/cda:ClinicalDocument/cda:effectiveTime" mode="observation" />

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->
      <!-- value -->
      <xsl:choose>
        <!-- 20261203 Claude (SG decision 2026-12-03): an INT value used to be written here as valueQuantity with
             UCUM code "{score}". It now falls through to the shared value templates like every other type:
             valueInteger when it has a value, dataAbsentReason when it is null-flavored. -->
        <xsl:when test="cda:value[1][@xsi:type = 'CD']">
          <xsl:apply-templates select="cda:value[1]" />
        </xsl:when>
        <!-- 20260729 Claude: Fix - valueBoolean was hard-coded "true" regardless of the actual value, so
             value xsi:type="BL" value="false" became true; now copies the value (a BL without @value falls through to
             the nullFlavor/default branches) -->
        <xsl:when test="cda:value[1][@xsi:type = 'BL'][@value]">
          <valueBoolean value="{cda:value[1]/@value}" />
        </xsl:when>
        <xsl:when test="cda:value[1][@nullFlavor]">
          <xsl:apply-templates select="cda:value[1]/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:value[1]" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- dataAbsentReason -->
      <!-- interpretation -->
      <xsl:apply-templates select="cda:interpretationCode" />
      <!-- note -->
      <!-- bodySite -->
      <xsl:apply-templates select="cda:targetSiteCode">
        <xsl:with-param name="pElementName" select="'bodySite'" />
      </xsl:apply-templates>

      <!-- method -->
      <xsl:call-template name="observation-method" />
      <!-- specimen -->
      <xsl:apply-templates
        select="ancestor::cda:organizer/cda:component/cda:procedure[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.415']] | ancestor::cda:organizer/cda:component/cda:procedure[cda:code[@code = '17636008']]"
        mode="reference">
        <xsl:with-param name="wrapping-elements">specimen</xsl:with-param>
      </xsl:apply-templates>
      <!-- device -->
      <!-- referenceRange -->
      <xsl:apply-templates select="cda:referenceRange" />
      <!-- hasMember -->
      <!-- 20260730 Claude: suppressed and null-flavored children excluded. A member on the suppression list never
           becomes a standalone resource (it maps to a component/extension), so emitting hasMember for it dangles -
           found on a template-less pregnancy-style observation whose 4.297/4.280 children are both suppressed
           (eICR-R1_1/cda-fhir-bundle sample). Same rule Composition's section-entry hoisting already applies. -->
      <xsl:for-each select="cda:entryRelationship/cda:observation[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])]">
        <hasMember>
          <xsl:apply-templates select="." mode="reference" />
        </hasMember>
      </xsl:for-each>
      <!-- derivedFrom -->
      <!-- component -->
    </Observation>
  </xsl:template>

  <!-- US Core Smoking Status -->
  <xsl:template match="cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.78']]">
    <Observation>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <status value="final" />
      <category>
        <coding>
          <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
          <code value="social-history" />
        </coding>
      </category>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">code</xsl:with-param>
      </xsl:apply-templates>
      <xsl:call-template name="subject-reference" />
      <!-- effectiveDateTime is required in Smoking Status -->
      <xsl:choose>
        <xsl:when test="cda:effectiveTime and not(cda:effectiveTime/@nullFlavor)">
          <xsl:apply-templates select="cda:effectiveTime">
            <xsl:with-param name="pStartElementName">effective</xsl:with-param>
          </xsl:apply-templates>
        </xsl:when>
        <xsl:when test="cda:effectiveTime/@nullFlavor">
          <effectiveDateTime>
            <xsl:apply-templates select="cda:effectiveTime/@nullFlavor" mode="data-absent-reason-extension" />
          </effectiveDateTime>
        </xsl:when>
        <xsl:otherwise>
          <effectiveDateTime>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </effectiveDateTime>
        </xsl:otherwise>
      </xsl:choose>

      <!-- performers (multiple) -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!-- if there are any specific performers in the component observations, get them -->
      <xsl:for-each select="cda:component/cda:observation/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="rename-reference-participant">
          <xsl:with-param name="pElementName">performer</xsl:with-param>
          <!-- 20260825 Claude (B15c): Observation.performer allows Organization but NOT Device
               (R4 base = us-core-observation-lab 3.1.1 = us-ph observation profiles 2.1.2) -->
          <xsl:with-param name="pOmitDeviceTargets" select="true()" />
        </xsl:apply-templates>
      </xsl:for-each>
      <!--<xsl:for-each select="cda:component/cda:observation[cda:performer/cda:assignedEntity]">
                <xsl:call-template name="performer-or-author" />
            </xsl:for-each>-->

      <xsl:choose>
        <xsl:when test="cda:value[@xsi:type = 'CD']">
          <xsl:apply-templates select="cda:value" />
        </xsl:when>
        <xsl:when test="cda:value[@nullFlavor]">
          <xsl:apply-templates select="cda:value/@nullFlavor" mode="data-absent-reason" />
        </xsl:when>
        <!-- 20260729 Claude: Fix - a smoking status value of any other type was silently dropped; now flagged so the
             data loss is visible (US Core Smoking Status requires a coded value, so non-CD values cannot be mapped) -->
        <xsl:when test="cda:value">
          <xsl:comment>WARNING: Smoking status value of type <xsl:value-of select="cda:value/@xsi:type" /> could not be mapped (valueCodeableConcept required)</xsl:comment>
        </xsl:when>
      </xsl:choose>
    </Observation>
  </xsl:template>

  <!-- 20261211 Claude (SG decision 2026-12-11, option 1): Observation.method from cda:methodCode.
       C-CDA allows more than one methodCode on an observation; FHIR Observation.method is 0..1, and each
       methodCode used to become its own method (a validator error). One methodCode is written exactly as
       before. With more than one, a single method holds every coding the separate ones would have had, in
       document order, and its text is their texts joined by "; ". -->
  <xsl:template name="observation-method">
    <xsl:variable name="vMethods">
      <xsl:apply-templates select="cda:methodCode">
        <xsl:with-param name="pElementName" select="'method'" />
        <xsl:with-param name="pIncludeCoding" select="true()" />
      </xsl:apply-templates>
    </xsl:variable>
    <xsl:choose>
      <xsl:when test="count($vMethods/fhir:method) le 1">
        <xsl:copy-of select="$vMethods/node()" />
      </xsl:when>
      <xsl:otherwise>
        <xsl:variable name="vTexts" select="distinct-values($vMethods/fhir:method/fhir:text/@value[normalize-space()])" />
        <method>
          <!-- an extension (a data-absent-reason from a null-flavored methodCode) only when no methodCode gave a coding, and then one -->
          <xsl:copy-of select="if ($vMethods/fhir:method/fhir:coding) then () else ($vMethods/fhir:method/fhir:extension)[1]" />
          <xsl:copy-of select="$vMethods/fhir:method/fhir:coding" />
          <xsl:if test="exists($vTexts)">
            <text value="{string-join($vTexts, '; ')}" />
          </xsl:if>
        </method>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
</xsl:stylesheet>
