<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

  <!-- Match if this is a substanceAdministration inside a Medication Administered, Admission Medication, or Procedures section, or Medications Section -->
  <!--<xsl:template match="
            cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.16'][@moodCode = 'EVN']
            [ancestor::*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.38'] or
            ancestor::*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.44'] or
            ancestor::*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.7.1'] or
            ancestor::*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.1.1']]" mode="bundle-entry">-->

  <!-- Match all substanceAdministration with moodCode of 'EVN' - this is an evoloving mapping in the C-CDA to FHIR project - will update when that group has decided on mapping -->
  <xsl:template match="cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.16'][@moodCode = 'EVN']" mode="bundle-entry">

    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <xsl:apply-templates select="cda:performer" mode="bundle-entry" />
    <!-- 20261124 Claude (RT-C1): companion organization-only PractitionerRole for an organization-only
         performer; see the performer note in the body templates below. Creates nothing for other shapes. -->
    <xsl:apply-templates select="cda:performer" mode="org-practitionerrole-entry" />

    <xsl:for-each select="cda:author | cda:informant">
      <xsl:apply-templates select="." mode="provenance" />
    </xsl:for-each>

    <xsl:apply-templates select="cda:consumable/cda:manufacturedProduct" mode="bundle-entry" />

    <xsl:apply-templates select="cda:entryRelationship/cda:*" mode="bundle-entry" />

    <!--<!-\- If this substanceAdministration is inside a Procedure, create a Medication for later reference in the Procedure -\->
        <xsl:apply-templates select="
                cda:consumable[../../../cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.12']] |
                cda:consumable[../../../cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.13']] |
                cda:consumable[../../../cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.14']]" mode="bundle-entry" />-->
  </xsl:template>

  <!-- SubstanceAdministration inside an Admission Medication -->
  <!-- 20260729 Claude: added explicit priority so this specific template beats the generalized one below -->
  <xsl:template match="cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.16'][@moodCode = 'EVN'][ancestor::*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.44']]" priority="2">
    <!-- 20260729 Claude: removed unused $dateAsserted variable (computed but never referenced; dateAsserted is a
         MedicationStatement element, not MedicationAdministration) -->
    <MedicationAdministration>
      <xsl:call-template name="add-meta" />
      <!-- Therapeutic Response to Medication -->
      <xsl:apply-templates select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.37']" mode="extension" />
      <xsl:apply-templates select="cda:id" />
      <!-- status -->
      <xsl:apply-templates select="cda:statusCode" mode="map-medication-status">
        <xsl:with-param name="pMoodCode" select="@moodCode" />
        <xsl:with-param name="pMedicationResource" select="'MedicationAdministration'" />
      </xsl:apply-templates>

      <!--<xsl:apply-templates select="cda:consumable" mode="medication-administration" />-->

      <xsl:for-each select="cda:consumable/cda:manufacturedProduct">
        <medicationReference>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </medicationReference>
      </xsl:for-each>

      <xsl:call-template name="subject-reference" />

      <!-- Doesn't make sense to have a repeat instruction inside a MedicationAdministration 
           If there is an effectiveTime with operator='A', treat as either period or an instant
           Also there can only be one effective[x] in a MedicationAdministration so just take the first one-->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C6): the administration time is
           now chosen by shape, not position. C-CDA does not fix the order of the administration
           effectiveTime (CONF:1098-7508) and the frequency one (operator="A", CONF:1098-7513), and
           with the frequency first the dates in the second element were never read. Take the first
           effectiveTime that is not a frequency and has a value, low or high; when there is none,
           effectiveTime[1] as before (so a frequency that carries a @value still gives a dateTime).
           The frequency itself is still not carried (SG: keep dropping it). -->
      <xsl:variable name="vAdministrationTime"
        select="(cda:effectiveTime[not(@operator = 'A')][@value or cda:low or cda:high], cda:effectiveTime[1])[1]" />
      <!-- 20261130 Claude (SG decision 2026-11-30): when no administration time can be written and the
           activity has a null-flavored effectiveTime (conformant CDA: the element is required, a value
           is not), write effectiveDateTime carrying a data-absent-reason taken from the nullFlavor,
           because effective[x] is 1..1. A frequency alone, with no null-flavored time, still gives none. -->
      <xsl:variable name="vEffective">
        <xsl:choose>
          <xsl:when test="$vAdministrationTime/cda:low or $vAdministrationTime/cda:high">
            <xsl:apply-templates select="$vAdministrationTime" mode="period">
              <xsl:with-param name="pElementName">effectivePeriod</xsl:with-param>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="$vAdministrationTime" mode="instant">
              <xsl:with-param name="pElementName">effectiveDateTime</xsl:with-param>
            </xsl:apply-templates>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:variable>
      <xsl:choose>
        <xsl:when test="$vEffective/*">
          <xsl:copy-of select="$vEffective/node()" />
        </xsl:when>
        <xsl:when test="cda:effectiveTime[@nullFlavor]">
          <effectiveDateTime>
            <xsl:apply-templates select="(cda:effectiveTime/@nullFlavor)[1]" mode="data-absent-reason-extension" />
          </effectiveDateTime>
        </xsl:when>
        <xsl:otherwise>
          <xsl:copy-of select="$vEffective/node()" />
        </xsl:otherwise>
      </xsl:choose>

      <!--<xsl:apply-templates select="cda:effectiveTime">
        <xsl:with-param name="pStartElementName">effective</xsl:with-param>
      </xsl:apply-templates>-->

      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C1 / register item B18f): was a fixed
           reference to the assignedEntity's uuid, which dangles unless the performer has an assignedPerson.
           MedicationAdministration.performer.actor cannot reference an Organization (Practitioner |
           PractitionerRole | Patient | RelatedPerson | Device), so an organization-only performer is
           referenced through the companion organization-only PractitionerRole, per the reference-target
           policy (pPersonOnlyTargets; the companion is created by the bundle-entry template above, mode
           org-practitionerrole-entry). An ids-only performer resolves to the participation matched by id
           or to the identifier-only Practitioner. A hollow performer resolved to a device is omitted. -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]][not(lcg:participation-target-kind(.) = 'device')]">
        <performer>
          <xsl:apply-templates select="." mode="rename-reference-participant">
            <xsl:with-param name="pElementName">actor</xsl:with-param>
            <xsl:with-param name="pPersonOnlyTargets" select="true()" />
          </xsl:apply-templates>
        </performer>
      </xsl:for-each>

      <!-- reasonReference (C-CDA Indication) -->
      <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.19']">
        <reasonReference>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </reasonReference>
      </xsl:for-each>

      <xsl:call-template name="get-dosage" />
    </MedicationAdministration>
  </xsl:template>

  <!-- 20260729 Claude: Fix - this body template was restricted to the Medications Administered / Procedures /
       Medications sections, so a 4.16 EVN Medication Activity anywhere else got a bundle entry (the bundle-entry
       match above is unrestricted) but only a fallback resource body. Section predicate removed; the Admission
       Medication template above keeps its own handling via priority -->
  <xsl:template
    match="cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.16'][@moodCode = 'EVN']" priority="1">
    <!-- 20260729 Claude: removed unused $dateAsserted variable (computed but never referenced; dateAsserted is a
         MedicationStatement element, not MedicationAdministration) -->
    <MedicationAdministration>
      <xsl:call-template name="add-meta" />
      <!-- Therapeutic Response to Medication -->
      <xsl:apply-templates select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.37']" mode="extension" />
      <xsl:apply-templates select="cda:id" />

      <!-- partOf: if this is contained in a procedure or substanceAdministration, reference that -->
      <xsl:if
        test="parent::cda:*/parent::cda:*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.12'] or parent::cda:*/parent::cda:*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.14'] or parent::cda:*/parent::cda:*/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.13'] or parent::cda:*/parent::cda:*/parent::cda:*/cda:substanceAdministration">
        <partOf>
          <reference value="urn:uuid:{parent::cda:*/parent::cda:*/@lcg:uuid}" />
        </partOf>
      </xsl:if>

      <!-- status -->
      <xsl:apply-templates select="cda:statusCode" mode="map-medication-status">
        <xsl:with-param name="pMoodCode" select="@moodCode" />
        <xsl:with-param name="pMedicationResource" select="'MedicationAdministration'" />
      </xsl:apply-templates>

      <xsl:for-each select="cda:consumable/cda:manufacturedProduct">
        <medicationReference>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </medicationReference>
      </xsl:for-each>

      <xsl:call-template name="subject-reference" />

      <!-- supportingInformation: anything in an entryRelationship that isn't already mapped -->
      <!-- 20260803 Claude (item 45/CDAFHIR-020): also skip null-flavored and suppressed children -
           the bundle-entry side drops both, so referencing them dangles (same rule as item 40/41). -->
      <xsl:for-each
        select="cda:entryRelationship/cda:*[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])][not(cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.37') and not(cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.19') and not(cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.118') and not(cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.147')]">
        <supportingInformation>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </supportingInformation>
      </xsl:for-each>

      <!-- Doesn't make sense to have a repeat instruction inside a MedicationAdministration 
                 If there is an effectiveTime with operator='A', treat as either period or an instant
                 Also there can only be one effective[x] in a MedicationAdministration so just take the first one-->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C6): the administration time is
           now chosen by shape, not position. C-CDA does not fix the order of the administration
           effectiveTime (CONF:1098-7508) and the frequency one (operator="A", CONF:1098-7513), and
           with the frequency first the dates in the second element were never read. Take the first
           effectiveTime that is not a frequency and has a value, low or high; when there is none,
           effectiveTime[1] as before (so a frequency that carries a @value still gives a dateTime).
           The frequency itself is still not carried (SG: keep dropping it). -->
      <xsl:variable name="vAdministrationTime"
        select="(cda:effectiveTime[not(@operator = 'A')][@value or cda:low or cda:high], cda:effectiveTime[1])[1]" />
      <!-- 20261130 Claude (SG decision 2026-11-30): when no administration time can be written and the
           activity has a null-flavored effectiveTime (conformant CDA: the element is required, a value
           is not), write effectiveDateTime carrying a data-absent-reason taken from the nullFlavor,
           because effective[x] is 1..1. A frequency alone, with no null-flavored time, still gives none. -->
      <xsl:variable name="vEffective">
        <xsl:choose>
          <xsl:when test="$vAdministrationTime/cda:low or $vAdministrationTime/cda:high">
            <xsl:apply-templates select="$vAdministrationTime" mode="period">
              <xsl:with-param name="pElementName">effectivePeriod</xsl:with-param>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="$vAdministrationTime" mode="instant">
              <xsl:with-param name="pElementName">effectiveDateTime</xsl:with-param>
            </xsl:apply-templates>
          </xsl:otherwise>
        </xsl:choose>
      </xsl:variable>
      <xsl:choose>
        <xsl:when test="$vEffective/*">
          <xsl:copy-of select="$vEffective/node()" />
        </xsl:when>
        <xsl:when test="cda:effectiveTime[@nullFlavor]">
          <effectiveDateTime>
            <xsl:apply-templates select="(cda:effectiveTime/@nullFlavor)[1]" mode="data-absent-reason-extension" />
          </effectiveDateTime>
        </xsl:when>
        <xsl:otherwise>
          <xsl:copy-of select="$vEffective/node()" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C1 / register item B18f): was a fixed
           reference to the assignedEntity's uuid, which dangles unless the performer has an assignedPerson.
           MedicationAdministration.performer.actor cannot reference an Organization (Practitioner |
           PractitionerRole | Patient | RelatedPerson | Device), so an organization-only performer is
           referenced through the companion organization-only PractitionerRole, per the reference-target
           policy (pPersonOnlyTargets; the companion is created by the bundle-entry template above, mode
           org-practitionerrole-entry). An ids-only performer resolves to the participation matched by id
           or to the identifier-only Practitioner. A hollow performer resolved to a device is omitted. -->
      <xsl:for-each select="cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]][not(lcg:participation-target-kind(.) = 'device')]">
        <performer>
          <xsl:apply-templates select="." mode="rename-reference-participant">
            <xsl:with-param name="pElementName">actor</xsl:with-param>
            <xsl:with-param name="pPersonOnlyTargets" select="true()" />
          </xsl:apply-templates>
        </performer>
      </xsl:for-each>

      <!-- reasonReference (C-CDA Indication) -->
      <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.19']">
        <reasonReference>
          <reference value="urn:uuid:{@lcg:uuid}" />
        </reasonReference>
      </xsl:for-each>

      <xsl:for-each select="cda:text">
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
      <!-- 20261212 Claude (SG decision 2026-12-12, option 1): the Medication Free Text Sig (C-CDA 22.4.147) when the
           dosage cannot hold it. dosage.text is written only with a dose or rate (mad-1, see get-dosage); with
           neither, the sig text used not to be carried. It is now a note, unless the medication's own text
           (the notes just above) already says the same thing. -->
      <xsl:variable name="vDosageOut">
        <xsl:call-template name="get-dosage" />
      </xsl:variable>
      <xsl:variable name="vSigNoteText">
        <xsl:call-template name="get-reference-text">
          <xsl:with-param name="pTextElement" select="(cda:entryRelationship/cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.147']/cda:text)[1]" />
        </xsl:call-template>
      </xsl:variable>
      <xsl:variable name="vOwnTexts" as="xs:string*">
        <xsl:for-each select="cda:text">
          <xsl:variable name="vOwn">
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
          <xsl:sequence select="normalize-space($vOwn)" />
        </xsl:for-each>
      </xsl:variable>
      <xsl:if test="normalize-space($vSigNoteText) and not($vDosageOut/fhir:dosage/fhir:text) and not(normalize-space($vSigNoteText) = $vOwnTexts)">
        <note>
          <text value="{normalize-space($vSigNoteText)}" />
        </note>
      </xsl:if>
      <xsl:copy-of select="$vDosageOut/node()" />
    </MedicationAdministration>
  </xsl:template>

  <xsl:template name="get-dosage">
    <xsl:if test="cda:routeCode[not(@nullFlavor) or cda:translation] or cda:doseQuantity[not(@nullFlavor)] or cda:approachSiteCode[not(@nullFlavor)] or cda:rateQuantity[not(@nullFlavor)]">
      <!-- 20261130 Claude (SG decision 2026-11-30): dosage is written only when it has content. A dose or rate
           given as a range gives no element here (MedicationAdministration has no range form), which
           used to leave an empty dose, rate or dosage. -->
      <xsl:variable name="vDosage">
        <xsl:apply-templates select="cda:approachSiteCode[not(@nullFlavor)]">
          <xsl:with-param name="pElementName">site</xsl:with-param>
        </xsl:apply-templates>
        <xsl:choose>
          <xsl:when test="cda:routeCode[not(@nullFlavor)]">
            <xsl:apply-templates select="cda:routeCode[not(@nullFlavor)]">
              <xsl:with-param name="pElementName">route</xsl:with-param>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:when test="cda:routeCode[@nullFlavor and cda:translation]">
            <xsl:apply-templates select="cda:routeCode/cda:translation">
              <xsl:with-param name="pElementName">route</xsl:with-param>
            </xsl:apply-templates>
          </xsl:when>
          <xsl:otherwise>
            <xsl:apply-templates select="cda:routeCode">
              <xsl:with-param name="pElementName">route</xsl:with-param>
            </xsl:apply-templates>
          </xsl:otherwise>
        </xsl:choose>
        <xsl:apply-templates select="cda:doseQuantity[not(@nullFlavor)]">
          <xsl:with-param name="pElementName">dose</xsl:with-param>
        </xsl:apply-templates>
        <xsl:apply-templates select="cda:rateQuantity[not(@nullFlavor)]">
          <xsl:with-param name="pElementName">rateQuantity</xsl:with-param>
        </xsl:apply-templates>
      </xsl:variable>
      <xsl:if test="$vDosage/*">
        <dosage>
          <!-- 20261211 Claude (SG decision 2026-12-11, option 1): the Medication Free Text Sig (C-CDA 22.4.147) is
               the dosage text. It was listed under supportingInformation with no resource behind it. FHIR
               requires a dose or rate in MedicationAdministration.dosage (mad-1), so the text is written only
               when one of them is there; text alone cannot open a dosage. -->
          <xsl:variable name="vSigText">
            <xsl:call-template name="get-reference-text">
              <xsl:with-param name="pTextElement" select="(cda:entryRelationship/cda:substanceAdministration[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.147']/cda:text)[1]" />
            </xsl:call-template>
          </xsl:variable>
          <xsl:if test="normalize-space($vSigText) and $vDosage/fhir:*[local-name() = 'dose' or starts-with(local-name(), 'rate')]">
            <text value="{normalize-space($vSigText)}" />
          </xsl:if>
          <xsl:copy-of select="$vDosage/node()" />
        </dosage>
      </xsl:if>
    </xsl:if>
  </xsl:template>

  <!-- 20260729 Claude: removed dead template cda:effectiveTime[IVL_TS] mode="medication-administration" - never
       invoked (and it emitted start/end children inside an effectiveDateTime element, which would have been invalid) -->

  <!-- 20260729 Claude: NOTE - this template's only caller is commented out (line ~50, replaced by medicationReference);
       kept in case the inline-CodeableConcept option is wanted again -->
  <xsl:template match="cda:consumable" mode="medication-administration">
    <medicationCodeableConcept>
      <xsl:for-each select="cda:manufacturedProduct/cda:manufacturedMaterial/cda:code[@code][@codeSystem]">
        <xsl:variable name="vCode" select="@code" />
        <coding>
          <system>
            <xsl:attribute name="value">
              <xsl:call-template name="convertOID">
                <xsl:with-param name="oid" select="@codeSystem" />
              </xsl:call-template>
            </xsl:attribute>
          </system>
          <code value="{@code}" />
          <!-- code/display mapping checks for FHIR's more stringent display checks - obviously this 
                        isn't going to catch everything, but will clean up testing errors -->
          <xsl:choose>
            <xsl:when test="$code-display-mapping/map[@code = $vCode]">
              <display>
                <xsl:attribute name="value">
                  <xsl:value-of select="$code-display-mapping/map[@code = $vCode]/@display" />
                </xsl:attribute>
              </display>
            </xsl:when>
            <xsl:when test="@displayName">
              <display value="{@displayName}" />
            </xsl:when>
          </xsl:choose>
        </coding>
      </xsl:for-each>
      <xsl:for-each select="cda:manufacturedProduct/cda:manufacturedMaterial/cda:code/cda:translation[@code][@codeSystem]">
        <xsl:variable name="vTranslationCode" select="@code" />
        <coding>
          <system>
            <xsl:attribute name="value">
              <xsl:call-template name="convertOID">
                <xsl:with-param name="oid" select="@codeSystem" />
              </xsl:call-template>
            </xsl:attribute>
          </system>
          <code value="{@code}" />
          <!-- code/display mapping checks for FHIR's more stringent display checks - obviously this 
                        isn't going to catch everything, but will clean up testing errors -->
          <xsl:choose>
            <xsl:when test="$code-display-mapping/map[@code = $vTranslationCode]">
              <display>
                <xsl:attribute name="value">
                  <xsl:value-of select="$code-display-mapping/map[@code = $vTranslationCode]/@display" />
                </xsl:attribute>
              </display>
            </xsl:when>
            <xsl:when test="@displayName">
              <display value="{@displayName}" />
            </xsl:when>
          </xsl:choose>
        </coding>
      </xsl:for-each>
      <xsl:for-each select="cda:manufacturedProduct/cda:manufacturedMaterial/cda:code[@nullFlavor]">
        <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
      </xsl:for-each>
    </medicationCodeableConcept>
  </xsl:template>

</xsl:stylesheet>
