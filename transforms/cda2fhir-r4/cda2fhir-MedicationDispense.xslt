<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

  <xsl:template
    match="cda:supply[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.18']] | cda:supply[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.17']][not(ancestor::cda:substanceAdministration[@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')])]"
    mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />
    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer" mode="bundle-entry" />

    <xsl:apply-templates select="cda:product/cda:manufacturedProduct" mode="bundle-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:entryRelationship/cda:*" mode="bundle-entry" />
  </xsl:template>

  <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C3): the tests in this file that asked for a
       substanceAdministration in mood INT now ask for INT, RQO, PRMS or PRP, the moods for which
       cda2fhir-MedicationRequest.xslt produces a MedicationRequest (and folds a nested Supply Order 22.4.17 into
       dispenseRequest). With INT only, a supply order under an RQO, PRMS or PRP medication was carried twice: in
       dispenseRequest and as a MedicationDispense. authorizingPrescription likewise now links a real dispense
       (22.4.18) to its MedicationRequest for all four moods, and for Planned Medication Activity (22.4.42) as
       well as Medication Activity (22.4.16). The same change is in the nested-statement loop of
       cda2fhir-Composition.xslt. -->
  <!-- Suppress C-CDA Supply Order if it's in a SubstanceAdministration with a moodCode of INT because it's data elements will be part of the MedicationRequest
         and not a standalone resource, but do want performer -->
  <!-- 20260729 Claude: Fix - the INT-suppression test used a hard-coded ../../../ axis depth, which breaks when the
       supply is nested one level deeper/shallower; now uses the ancestor axis (here, in the match above, and in the
       pTargetUUID below) -->
  <xsl:template match="cda:supply[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.17']][ancestor::cda:substanceAdministration[@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')]]" mode="bundle-entry">
    <xsl:apply-templates select="cda:performer" mode="bundle-entry" />

    <xsl:for-each select="cda:performer[position() > 1]">
      <xsl:apply-templates select="." mode="provenance">
        <xsl:with-param name="pTargetUUID" select="ancestor::cda:substanceAdministration[@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')][1]/@lcg:uuid" />
      </xsl:apply-templates>
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="cda:supply[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.18' or @root = '2.16.840.1.113883.10.20.22.4.17']]">
    <MedicationDispense>
      <xsl:call-template name="add-meta" />
      <xsl:apply-templates select="cda:id" />
      <!-- status -->
      <!-- 20260729 Claude: Fix - status was only emitted for INT mood or statusCode completed/aborted, but
           MedicationDispense.status is required 1..1; added the remaining ActStatus mappings and an 'unknown' default -->
      <xsl:choose>
        <xsl:when test="@moodCode = 'INT'">
          <status value="preparation" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'completed'">
          <status value="completed" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'aborted'">
          <status value="stopped" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'active'">
          <status value="in-progress" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'new'">
          <status value="preparation" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'held' or cda:statusCode/@code = 'suspended'">
          <status value="on-hold" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'cancelled'">
          <status value="cancelled" />
        </xsl:when>
        <xsl:when test="cda:statusCode/@code = 'nullified'">
          <status value="entered-in-error" />
        </xsl:when>
        <xsl:otherwise>
          <status value="unknown" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- medicationCodeableConcept -->
      <!-- A cda supply doesn't have to have a product, but a FHIR MedicationDispense has to have a medication
                 if there isn't a product, get the containing substanceAdministration consumable -->
      <xsl:choose>
        <xsl:when test="cda:product">
          <!--<xsl:apply-templates select="cda:product" mode="medication-dispense" />-->
          <xsl:for-each select="cda:product/cda:manufacturedProduct">
            <medicationReference>
              <reference value="urn:uuid:{@lcg:uuid}" />
            </medicationReference>
          </xsl:for-each>
        </xsl:when>
        <xsl:when test="ancestor::cda:substanceAdministration/cda:consumable">
          <!--                    <xsl:apply-templates select="ancestor::cda:substanceAdministration/cda:consumable" mode="medication-dispense" />        -->
          <xsl:for-each select="ancestor::cda:substanceAdministration/cda:consumable/cda:manufacturedProduct">
            <medicationReference>
              <reference value="urn:uuid:{@lcg:uuid}" />
            </medicationReference>
          </xsl:for-each>
        </xsl:when>
        <xsl:otherwise>
          <medicationReference>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </medicationReference>
        </xsl:otherwise>
      </xsl:choose>

      <xsl:call-template name="subject-reference" />

      <!-- supportingInformation: anything in an entryRelationship that isn't already mapped -->
      <!-- 20260803 Claude (item 45/CDAFHIR-021): also skip null-flavored and suppressed children -
           the bundle-entry side drops both, so referencing them dangles (same rule as item 40/41). -->
      <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])][not(cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.118')][not(cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.147')]">
        <supportingInformation>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </supportingInformation>
      </xsl:for-each>

      <!-- performer -->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C1 / register item B18f): was a fixed
           reference to the assignedEntity's uuid, which dangles unless the performer has an assignedPerson
           (a pharmacy organization as the only performer is a common shape). Now through
           rename-reference-participant: person -> PractitionerRole, organization only -> the Organization
           (MedicationDispense.performer.actor allows it), ids only -> the participation matched by id or
           the identifier-only Practitioner. -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]]">
        <performer>
          <xsl:apply-templates select="." mode="rename-reference-participant">
            <xsl:with-param name="pElementName">actor</xsl:with-param>
          </xsl:apply-templates>
        </performer>
      </xsl:for-each>
      <xsl:if test="ancestor::cda:substanceAdministration[cda:templateId/@root = ('2.16.840.1.113883.10.20.22.4.16', '2.16.840.1.113883.10.20.22.4.42')][@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')]">
        <!-- TODO: Add the MedicationDispense directly to the parent of the prescription (i.e. the section, intervention, or care plan). If not, it may not get pulled in via $document -->
        <authorizingPrescription>
          <xsl:apply-templates select="ancestor::cda:substanceAdministration[cda:templateId/@root = ('2.16.840.1.113883.10.20.22.4.16', '2.16.840.1.113883.10.20.22.4.42')][@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')][1]" mode="reference" />
        </authorizingPrescription>
      </xsl:if>
      <xsl:apply-templates select="cda:quantity" mode="medication-dispense" />
      <xsl:apply-templates select="ancestor::cda:substanceAdministration/cda:effectiveTime[@xsi:type = 'IVL_TS']" mode="medication-dispense" />
      <xsl:if test="cda:effectiveTime/@value">
        <whenHandedOver value="{lcg:cdaTS2date(cda:effectiveTime/@value)}" />
      </xsl:if>
    </MedicationDispense>
  </xsl:template>

  <xsl:template match="cda:effectiveTime[@xsi:type = 'IVL_TS'][cda:high/@value][cda:low/@value]" mode="medication-dispense">
    <xsl:variable name="days">
      <xsl:value-of select="days-from-duration(xs:date(substring(lcg:cdaTS2date(cda:high/@value), 1, 10)) - xs:date(substring(lcg:cdaTS2date(cda:low/@value), 1, 10)))" />
    </xsl:variable>
    <daysSupply>
      <value value="{$days}" />
    </daysSupply>
  </xsl:template>

  <xsl:template match="cda:quantity" mode="medication-dispense">
    <quantity>
      <xsl:choose>
        <xsl:when test="@nullFlavor">
          <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:if test="@value">
            <value value="{lcg:fhirDecimal(@value)}" />
          </xsl:if>
          <xsl:if test="@unit">
            <unit value="{@unit}" />
          </xsl:if>
        </xsl:otherwise>
      </xsl:choose>
    </quantity>
  </xsl:template>

  <!-- 20260729 Claude: NOTE - the cda:product|cda:consumable mode="medication-dispense" template's only callers are
       commented out above (replaced by medicationReference); kept in case the inline-CodeableConcept option is wanted -->
  <xsl:template match="cda:product | cda:consumable" mode="medication-dispense">
    <xsl:for-each select="cda:manufacturedProduct/cda:manufacturedMaterial/cda:code">
      <xsl:call-template name="newCreateCodableConcept">
        <xsl:with-param name="pElementName">medicationCodeableConcept</xsl:with-param>
      </xsl:call-template>
    </xsl:for-each>
  </xsl:template>

</xsl:stylesheet>
