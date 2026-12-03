<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com" version="2.0" exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml">

  <!-- Creating a global var here to contain extra lcg:uuid for use later if Problem and/or Result section is missing -->
  <xsl:variable name="vNodeExtraUUIDs">
    <xsl:variable name="vExtraNodes">
      <cda:extraNodes>
        <cda:nodeCondition />
        <cda:nodeResult />
      </cda:extraNodes>
    </xsl:variable>
    <xsl:apply-templates select="$vExtraNodes" mode="add-uuids" />
  </xsl:variable>

  <xsl:template match="cda:ClinicalDocument" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <!-- 20261124 Claude (SG decision 2026-11-24): cda:inFulfillmentOf is no longer mapped. It gave a
         ServiceRequest for the order and, on the Composition, the C-CDA on FHIR extension
         http://hl7.org/fhir/us/ccda/StructureDefinition/OrderExtension. The eCR IG does not define that
         extension (eicr-composition has no place for a fulfilled order), so it was a validator error,
         and an eICR has no orders to fulfil. The order still shows in the Composition narrative. -->

    <xsl:apply-templates select="cda:recordTarget" mode="bundle-entry" />
    <xsl:apply-templates select="cda:componentOf/cda:encompassingEncounter" mode="bundle-entry" />
    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <xsl:apply-templates select="cda:custodian" mode="bundle-entry" />
    <xsl:apply-templates select="cda:authorization" mode="bundle-entry" />
    <xsl:apply-templates select="cda:legalAuthenticator" mode="bundle-entry" />
    <xsl:apply-templates select="cda:authenticator" mode="bundle-entry" />
    <!-- ECON (emergency contact) participants are dealt with separately -->
    <xsl:apply-templates select="cda:participant[not(cda:associatedEntity[@classCode = 'ECON'])]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:documentationOf/cda:serviceEvent" mode="bundle-entry" />
    <!-- <xsl:apply-templates select="cda:informationRecipient/cda:intendedRecipient/cda:receivedOrganization" mode="bundle-entry" />-->
    <xsl:apply-templates select="cda:dataEnterer" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informationRecipient" mode="bundle-entry" />
    <xsl:apply-templates select="cda:informant" mode="bundle-entry" />
    <!-- <xsl:apply-templates select="cda:documentationOf/cda:serviceEvent[cda:code[@code = 'PHC1464']]/cda:performer" mode="bundle-entry" />-->

    <xsl:apply-templates select="//cda:section/cda:author" mode="bundle-entry" />
    <!-- Create a DocumentReference for any existing transform relatedDocument -->
    <xsl:apply-templates select="//cda:relatedDocument[@typeCode = 'XFRM']" mode="bundle-entry" />
    <!-- Create a DocumentReference for the CDA document that is being transformed so we can store the setId and versionNumber-->
    <xsl:apply-templates select="//cda:ClinicalDocument" mode="manual-bundle-entry" />
    
    <!-- Provenance -->
    <!-- Create a Provenance for any existing transform relatedDocument -->
    <xsl:apply-templates select="//cda:relatedDocument[@typeCode = 'XFRM']" mode="provenance" />
    <!-- Create a Provenance for ClinicalDocument/author so we can store the time -->
    <xsl:apply-templates select="cda:author" mode="provenance" />
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A12): a Provenance for each section author
         of a section that is carried: recorded = the author time (document time when there is none), agent =
         the author, target = the Composition with the targetElement extension naming the section's id. -->
    <xsl:for-each select="//cda:section[not(lcg:section-is-omitted(.))]">
      <xsl:apply-templates select="lcg:section-authors(.)" mode="provenance">
        <xsl:with-param name="pTargetUUID" select="/cda:ClinicalDocument/@lcg:uuid" />
        <xsl:with-param name="pTargetElementId" select="lcg:section-element-id(.)" />
      </xsl:apply-templates>
    </xsl:for-each>
    
    <!-- Create a Provenance for the CDA document that is being transformed so we can store the setId and versionNumber-->
    <xsl:apply-templates select="//cda:ClinicalDocument" mode="provenance" />
    
    <!-- The ClinicalDocument/dataEnterer and informant will be referenced from the Provenance resource -->
    <xsl:apply-templates select="cda:dataEnterer" mode="provenance" />
    <xsl:apply-templates select="cda:informant" mode="provenance" />
    <!-- The ClinicalDocument/legalAuthenticator and authenticator can have digital signatures. If this is the case, create Provenance resources, 
            include the dig sig and a reference back to the Composition -->
    <xsl:apply-templates select="cda:legalAuthenticator[sdtc:signatureText]" mode="provenance" />
    <xsl:apply-templates select="cda:authenticator[sdtc:signatureText]" mode="provenance" />
    <xsl:apply-templates select="cda:documentationOf/cda:serviceEvent[cda:code[@code = 'PHC1464']]/cda:performer" mode="provenance" />
    

    <!-- Problem List is a required eICR section, if it's missing, we need to add a empty Condition bundle entry to
             satisfy IG requirements, also get the id for use referencing later -->
    <!-- 20260803 Claude (CDAFHIR-012): these placeholders satisfy eICR-specific section requirements,
         but they ran for EVERY document type - an RR document (which has no Problem/Results sections
         by design) received a fabricated us-ph-condition Condition and an empty lab Observation.
         Now gated on $gvCurrentIg = 'eICR', matching the eICR-only section synthesis they support. -->
    <xsl:if test="$gvCurrentIg = 'eICR' and (not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.5.1') or //cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.5.1'][not(cda:entry)])">
      <xsl:call-template name="create-empty-condition">
        <xsl:with-param name="pUUID" select="$vNodeExtraUUIDs/cda:extraNodes/cda:nodeCondition/@lcg:uuid" />
      </xsl:call-template>
    </xsl:if>
    <!-- Results is a required eICR section, if it's missing, we need to add a empty Lab Result Observation bundle entry to
             satisfy IG requirements, also get the id for use referencing later -->
    <xsl:if test="$gvCurrentIg = 'eICR' and (not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.3.1') or //cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.3.1'][not(cda:entry)])">
      <xsl:call-template name="create-empty-result">
        <xsl:with-param name="pUUID" select="$vNodeExtraUUIDs/cda:extraNodes/cda:nodeResult/@lcg:uuid" />
      </xsl:call-template>
    </xsl:if>
  </xsl:template>

  <xsl:template match="cda:ClinicalDocument">
    <xsl:variable name="newSetIdUUID">
      <xsl:choose>
        <xsl:when test="cda:setId">
          <xsl:value-of select="cda:setId/@lcg:uuid" />
        </xsl:when>
        <xsl:otherwise>
          <xsl:value-of select="@lcg:uuid" />
        </xsl:otherwise>
      </xsl:choose>
    </xsl:variable>
    <Composition>

      <xsl:call-template name="add-meta" />

      <!-- 20260821 Claude (item 054): guards tightened from @code (an existence test that an EMPTY
           code="" attribute passes) to normalize-space(@code), and the emitted value normalized -
           the same defect shape as the Patient.communication fix, closed across the file. -->
      <xsl:if test="normalize-space(cda:languageCode/@code)">
        <language>
          <xsl:attribute name="value">
            <xsl:value-of select="normalize-space(cda:languageCode/@code)" />
          </xsl:attribute>
        </language>
      </xsl:if>

      <text>
        <status value="generated" />
        <xsl:choose>
          <xsl:when test="normalize-space(cda:languageCode/@code)">
            <!-- 20260803 Claude (CDAFHIR-010): xml:lang/lang were hardcoded en-US; now taken from the
                 document's languageCode (Composition.language just above already did this). -->
            <div xmlns="http://www.w3.org/1999/xhtml" xml:lang="{normalize-space(cda:languageCode/@code)}" lang="{normalize-space(cda:languageCode/@code)}">
              <xsl:call-template name="CDAtext" />
            </div>
          </xsl:when>
          <xsl:otherwise>
            <div xmlns="http://www.w3.org/1999/xhtml">
              <xsl:call-template name="CDAtext" />
            </div>
          </xsl:otherwise>
        </xsl:choose>
      </text>
      <!-- ClinicalDocument.setId maps to Composition.identifier and ClinicalDocument.id maps to Bundle.id (see FHIR Composition documentation) 
                 - the SAXON-PE transformed values go in the above elements
          
               But need to preserve indentifying meta-data of the transformed CDA document
                - for eCR versionNumber will go into the official FHIR extension
                - for others versionNumber will go into the C-CDA on FHIR extension in Composition 
            -->
      <!-- 20261203 Claude (SG decision 2026-12-03): a missing versionNumber used to be written as "1" for
           both eICR and RR, a value the source never gave. Now, by the absent-data policy:
           - eICR: the CDA requires versionNumber (CONF:4527-459), so nothing is written and the
             eicr-composition error (the extension is 1..1) is the signal to the sender;
           - RR: the CDA does not require it but rr-composition requires the extension, so it is written
             with a data-absent-reason on valueString. -->
      <xsl:comment>Version Number</xsl:comment>
      <xsl:choose>
        <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.1.2'] and not(normalize-space(cda:versionNumber/@value))">
          <extension url="http://hl7.org/fhir/StructureDefinition/composition-clinicaldocument-versionNumber">
            <valueString>
              <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                <valueCode value="unknown" />
              </extension>
            </valueString>
          </extension>
        </xsl:when>
        <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2'] and not(normalize-space(cda:versionNumber/@value))">
          <xsl:comment>WARNING: ClinicalDocument/versionNumber is missing; no version number extension is written</xsl:comment>
        </xsl:when>
        <xsl:otherwise>
          <xsl:apply-templates select="cda:versionNumber" />
        </xsl:otherwise>
      </xsl:choose>

      <!-- InformationRecipient extension -->
      <xsl:for-each select="cda:informationRecipient">
        <xsl:apply-templates select="." mode="extension" />
      </xsl:for-each>
      <!-- eICR Initiation Type Extension -->
      <xsl:for-each select="cda:documentationOf/cda:serviceEvent[cda:code[@code = 'PHC1464']]">
        <xsl:apply-templates select="." mode="extension" />
      </xsl:for-each>

      <xsl:choose>
        <xsl:when test="cda:setId">
          <xsl:apply-templates select="cda:setId" />
        </xsl:when>
        <!-- 20261203 Claude (SG decision 2026-12-03): no generated identifier when the source has no setId.
             RR: setId is optional in the CDA (CONF:1198-5261) and rr-composition requires the identifier,
             so the value carries a data-absent-reason. eICR: setId is required in the CDA (CONF:4527-458),
             so nothing is written and the profile error is the signal to the sender. -->
        <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.1.2']">
          <identifier>
            <value>
              <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                <valueCode value="unknown" />
              </extension>
            </value>
          </identifier>
        </xsl:when>
        <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2']">
          <xsl:comment>WARNING: ClinicalDocument/setId is missing; no Composition.identifier is written</xsl:comment>
        </xsl:when>
        <xsl:otherwise>
          <identifier>
            <system value="urn:ietf:rfc:3986" />
            <value value="urn:uuid:{$newSetIdUUID}" />
          </identifier>
        </xsl:otherwise>
      </xsl:choose>
      <status value="final" />
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">type</xsl:with-param>
      </xsl:apply-templates>
      <subject>
        <reference value="urn:uuid:{cda:recordTarget/@lcg:uuid}" />
      </subject>
      <xsl:if test="cda:componentOf/cda:encompassingEncounter">
        <encounter>
          <xsl:apply-templates select="cda:componentOf/cda:encompassingEncounter" mode="reference" />
        </encounter>
      </xsl:if>
      <!-- 20260803 Claude (item 43/CDAFHIR-008): cdaTS2date takes exactly one xs:string, so a
           null-flavored ClinicalDocument effectiveTime (no @value) killed the whole transform with
           XPTY0004 (reproduced). The absent case: see the otherwise branch below. -->
      <xsl:choose>
        <xsl:when test="cda:effectiveTime/@value">
      <date>
        <xsl:attribute name="value">
          <xsl:value-of select="lcg:cdaTS2date(cda:effectiveTime/@value)" />
        </xsl:attribute>
      </date>
        </xsl:when>
        <xsl:otherwise>
          <!-- 20261203 Claude (SG decision 2026-12-03): the CDA requires a document effectiveTime with a value, so
               nothing is written here (it used to be a data-absent-reason). -->
          <xsl:comment>WARNING: ClinicalDocument/effectiveTime has no value; no Composition.date is written</xsl:comment>
        </xsl:otherwise>
      </xsl:choose>
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A10): was a reference to the assignedAuthor's
           uuid whatever the author contained. A PractitionerRole exists there only when the author has an
           assignedPerson, so an author with an organization and no person (valid: assignedPerson is SHOULD,
           CONF:4527-1130) left Composition.author dangling although the Organization was in the bundle and
           eicr-composition allows it as a target. Now: person -> PractitionerRole; device -> Device (also when the
           device author has an organization, as before); organization only -> Organization; ids only -> the
           assignedAuthor (matched by id, or the identifier-only Practitioner). Not get-author-uuid: that helper
           prefers the organization over the device, which would change the target for device authors. -->
      <xsl:for-each select="cda:author">
        <xsl:call-template name="composition-author-reference" />
      </xsl:for-each>
      <!-- 20260902 Claude (register B1-complex, SG decision 2026-09-02): Composition.title is 1..1
           in both eicr-composition and rr-composition, so the omit-when-absent convention is
           unavailable and the unguarded value-of emitted value="" when ClinicalDocument/title was
           absent, empty, or null-flavored without text (latent - zero corpus reachability). SG's
           fallback: always "Initial Public Health Case Report". A real title passes through
           byte-for-byte, exactly as before. -->
      <xsl:choose>
        <xsl:when test="normalize-space(cda:title)">
      <title>
        <xsl:attribute name="value">
          <xsl:value-of select="cda:title" />
        </xsl:attribute>
      </title>
        </xsl:when>
        <!-- 20261203 Claude (SG decision 2026-12-03): the fallback text is the title the eICR template fixes
             (CONF:4527-109), so it is used for an eICR only. The RR template does not fix its title, so an RR
             with no title gets none and the profile error is the signal to the sender. -->
        <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.1.2']">
          <xsl:comment>WARNING: ClinicalDocument/title is missing; no Composition.title is written</xsl:comment>
        </xsl:when>
        <xsl:otherwise>
          <title value="Initial Public Health Case Report" />
        </xsl:otherwise>
      </xsl:choose>
      <!-- Composition.confidentiality is deprecated IN R5. 
                eCR is R4.
                For R5 Use Composition.meta.security instead with a code from http://terminology.hl7.org/ValueSet/v3-ConfidentialityClassification -->

      <xsl:if test="cda:confidentialityCode/@code">
        <confidentiality>
          <xsl:attribute name="value">
            <xsl:value-of select="cda:confidentialityCode/@code" />
          </xsl:attribute>
        </confidentiality>
      </xsl:if>

      <xsl:for-each select="cda:legalAuthenticator | cda:authenticator">
        <attester>
          <xsl:choose>
            <xsl:when test="local-name(.) = 'legalAuthenticator'">
              <mode value="legal" />
            </xsl:when>
            <xsl:otherwise>
              <mode value="professional" />
            </xsl:otherwise>
          </xsl:choose>
          <xsl:if test="cda:time/@value">
            <time value="{lcg:cdaTS2date(cda:time/@value)}" />
          </xsl:if>
          <!-- 20261124 Claude (RT-A10): was the assignedEntity's uuid as is; see get-participation-uuid in
               c-to-fhir-utility.xslt. attester.party allows Organization. -->
          <xsl:variable name="vPartyUUID">
            <xsl:call-template name="get-participation-uuid">
              <xsl:with-param name="pParticipation" select="." />
            </xsl:call-template>
          </xsl:variable>
          <party>
            <reference value="urn:uuid:{$vPartyUUID}" />
          </party>
        </attester>
      </xsl:for-each>

      <custodian>
        <xsl:apply-templates select="cda:custodian" mode="reference" />
      </custodian>

      <!-- relatesTo:sliceTransformed - Document or Composition that this Composition is transformed from 
                 ClinicalDocument.id (globally unique)  -->
      <relatesTo>
        <code value="transforms" />
        <xsl:apply-templates select="cda:id">
          <xsl:with-param name="pElementName">targetIdentifier</xsl:with-param>
        </xsl:apply-templates>
      </relatesTo>

      <!-- relatesTo:sliceReplaced - Document or Composition that this Composition replaces (later version) 
                    Bundle.identifier = ClinicalDocument.id
                    Composition.identifier is equivalent to ClinicalDocument.setId in CDA
                    Composition.versionNumber = ClinicalDocument.versionNumber in CDA
                    ClinicalDocument.id is globally unique, can get versionNumber and setId from this globally unique id
            -->
      <xsl:for-each select="cda:relatedDocument[@typeCode = 'RPLC']">
        <relatesTo>
          <code value="replaces" />
          <xsl:apply-templates select="cda:parentDocument/cda:id">
            <xsl:with-param name="pElementName">targetIdentifier</xsl:with-param>
          </xsl:apply-templates>
        </relatesTo>
      </xsl:for-each>

      <!--<!-\- 20260423 SG: Added code to transform already exising relatesTo data element -\->
      <!-\- relatesTo:sliceReplaced - Document or Composition that this Composition trasnforms 
                    Bundle.identifier = ClinicalDocument.id
                    Composition.identifier is equivalent to ClinicalDocument.setId in CDA
                    Composition.versionNumber = ClinicalDocument.versionNumber in CDA
                    ClinicalDocument.id is globally unique, can get versionNumber and setId from this globally unique id
            -\->
      <xsl:for-each select="cda:relatedDocument[@typeCode = 'XFRM']">
        <relatesTo>
          <code value="transforms" />
          <xsl:apply-templates select="." mode="reference">
            <xsl:with-param name="pElementName">targetReference</xsl:with-param>
          </xsl:apply-templates>
        </relatesTo>
      </xsl:for-each>-->

      <!--<xsl:for-each select="cda:relatedDocument[@typeCode = 'XFRM']">
        <relatesTo>
          <code value="transforms" />
          <reference>
            <xsl:apply-templates select="cda:parentDocument" />
          </reference>
          <!-\-<xsl:apply-templates select="cda:parentDocument/cda:id">
                <xsl:with-param name="pElementName">targetIdentifier</xsl:with-param>
              </xsl:apply-templates>-\->
        </relatesTo>
      </xsl:for-each>-->

      <!-- event -->
      <xsl:apply-templates select="cda:documentationOf/cda:serviceEvent[not(cda:code[@code = 'PHC1464'])]" mode="reference">
        <xsl:with-param name="wrapping-elements">event/detail</xsl:with-param>
      </xsl:apply-templates>
      <!-- sections -->
      <xsl:apply-templates select="cda:component/cda:structuredBody/cda:component/cda:section" />
      <!-- If this is eICR and there are missing required sections 
                 (required: Reason for Visit, Chief Complaint, History of Present Illness, Problems, Results, Medication Adminstration, Social History) 
                 add them with no data -->

      <!-- Reason for Visit is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.12')">
        <section>
          <title value="REASON FOR VISIT" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="29299-5" />
              <display value="Reason for visit Narrative" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
        </section>
      </xsl:if>
      <!-- Chief Complaint is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.1')">
        <section>
          <title value="CHIEF COMPLAINT" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="10154-3" />
              <display value="Chief complaint Narrative - Reported" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
        </section>
      </xsl:if>
      <!-- History of Present Illness is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '1.3.6.1.4.1.19376.1.5.3.1.3.4')">
        <section>
          <title value="HISTORY OF PRESENT ILLNESS" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="10164-2" />
              <display value="History of Present illness Narrative" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
        </section>
      </xsl:if>
      <!-- Problem List is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.5.1')">
        <section>
          <title value="PROBLEM LIST" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="11450-4" />
              <display value="Problem list - Reported" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
          <!-- Add an empty condition here to satisfy IG constraint -->
          <entry>
            <reference value="urn:uuid:{$vNodeExtraUUIDs/cda:extraNodes/cda:nodeCondition/@lcg:uuid}" />
          </entry>
        </section>
      </xsl:if>
      <!-- Results is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.3.1')">
        <section>
          <title value="RESULTS" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="30954-2" />
              <!-- 20260729 Claude: LOINC renamed this term from '... Narrative' to '... note'; the old string is now
                   a Display_Name_for__should_be_one_of__instead_of error against the eCR IG, and because the eICR
                   Document Bundle discriminates its Composition slice by profile, that one error also produced a
                   phantom "no matching slice" error at Bundle level. Confirmed current for LOINC 2.82 via $lookup on
                   tx.fhir.org. Only 30954-2 and 29762-2 drifted; the other five synthesised section displays below
                   are still correct. Hard-coding any display pins us to a LOINC version - display is optional and
                   dropping it here would be the durable fix if this churns again. -->
              <display value="Relevant diagnostic tests/laboratory data note" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
          <!-- Add an empty result here to satisfy IG constraint -->
          <entry>
            <reference value="urn:uuid:{$vNodeExtraUUIDs/cda:extraNodes/cda:nodeResult/@lcg:uuid}" />
          </entry>
        </section>
      </xsl:if>
      <!-- Medications Administered is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.38')">
        <section>
          <title value="MEDICATIONS ADMINISTERED" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="29549-3" />
              <display value="Medication administered Narrative" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
        </section>
      </xsl:if>
      <!-- Social History is a required eICR section, if it's missing, add it with text of "no information" -->
      <xsl:if test="($gvCurrentIg = 'eICR') and not(//cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.17')">
        <section>
          <title value="SOCIAL HISTORY" />
          <code>
            <coding>
              <system value="http://loinc.org" />
              <code value="29762-2" />
              <!-- 20260729 Claude: LOINC renamed to '... note' - see the note on 30954-2 above -->
              <display value="Social history note" />
            </coding>
          </code>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">No information</div>
          </text>
        </section>
      </xsl:if>
    </Composition>
  </xsl:template>

  <xsl:template match="cda:ClinicalDocument/cda:versionNumber">
    <!-- SG 20191204: eCR & RR use the "official" FHIR extension for version number - added logic to use -->
    <xsl:choose>
      <xsl:when test="($gvCurrentIg = 'eICR' or $gvCurrentIg = 'RR')">
        <extension url="http://hl7.org/fhir/StructureDefinition/composition-clinicaldocument-versionNumber">
          <valueString value="{@value}" />
        </extension>
      </xsl:when>
      <xsl:otherwise>
        <extension url="http://hl7.org/fhir/us/ccda/StructureDefinition/VersionNumber">
          <valueInteger value="{@value}" />
        </extension>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <!-- 20261125 Claude (RT-A12): the reference for an author, used for Composition.author and for
       Composition.section.author. Moved unchanged out of the Composition template. Context: cda:author. -->
  <xsl:template name="composition-author-reference">
    <author>
      <reference>
        <xsl:attribute name="value">
          <xsl:text>urn:uuid:</xsl:text>
          <xsl:choose>
            <xsl:when test="cda:assignedAuthor/cda:assignedPerson">
              <xsl:value-of select="cda:assignedAuthor/@lcg:uuid" />
            </xsl:when>
            <xsl:when test="cda:assignedAuthor/cda:assignedAuthoringDevice">
              <xsl:value-of select="cda:assignedAuthor/cda:assignedAuthoringDevice/@lcg:uuid" />
            </xsl:when>
            <xsl:when test="cda:assignedAuthor/cda:representedOrganization">
              <xsl:value-of select="cda:assignedAuthor/cda:representedOrganization/@lcg:uuid" />
            </xsl:when>
            <xsl:otherwise>
              <xsl:value-of select="cda:assignedAuthor/@lcg:uuid" />
            </xsl:otherwise>
          </xsl:choose>
        </xsl:attribute>
      </reference>
    </author>
  </xsl:template>

  <xsl:template match="cda:section">

    <xsl:variable name="vSectionText">
      <xsl:value-of select="cda:text/string()" />
    </xsl:variable>

    <xsl:choose>
      <!-- Don't want the encounters section if this is eICR - the encounter information goes in Composition.Encounter-->
      <!-- 20261125 Claude (RT-A12): the three tests that were here are now lcg:section-is-omitted
           (c-to-fhir-utility.xslt), unchanged, so the section-author Provenance uses the same rules:
           the eICR encounters section; an eICR section with nullFlavor NI, no entry and no text that
           is not one of the required sections; an eICR section that must have an entry, with
           nullFlavor NI and no entry. -->
      <xsl:when test="lcg:section-is-omitted(.)" />

      <xsl:otherwise>
        <section>
          <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A12): a section that has an
               author gets an id, so that the author's Provenance can point at this section (its target
               is the Composition, with the targetElement extension naming this id). -->
          <xsl:if test="lcg:section-authors(.)">
            <xsl:attribute name="id" select="lcg:section-element-id(.)" />
          </xsl:if>
          <!-- Start: Section Extensions -->
          <xsl:if test="cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.2.3'] or cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.2.2']">
            <xsl:apply-templates select="." mode="extension" />
          </xsl:if>
          <!-- End: Section Extensions -->

          <!-- Only want title if it exists in the source document, don't want an empty title -->
          <xsl:if test="cda:title">
            <title>
              <xsl:attribute name="value" select="cda:title" />
            </title>
          </xsl:if>
          <xsl:apply-templates select="cda:code">
            <xsl:with-param name="pElementName">code</xsl:with-param>
          </xsl:apply-templates>
          <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A12): section authors. Resources
               were created for them (bundle-entry template above) but nothing referenced them. The target
               is chosen exactly as for Composition.author. The author's time cannot go here; it is
               Provenance.recorded on the Provenance created for each section author. -->
          <xsl:for-each select="lcg:section-authors(.)">
            <xsl:call-template name="composition-author-reference" />
          </xsl:for-each>
          <text>
            <xsl:choose>
              <xsl:when test="count(cda:entry) = count(cda:entry[@typeCode = 'DRIV'])">
                <status value="generated" />
              </xsl:when>
              <xsl:otherwise>
                <status value="additional" />
              </xsl:otherwise>
            </xsl:choose>
            <div xmlns="http://www.w3.org/1999/xhtml">
              <!-- MD: just in case there is no cda:text, add <p>No information</p> to avoid validation error -->
              <xsl:choose>
                <xsl:when test="$vSectionText/string()">
                  <xsl:apply-templates select="cda:text" />
                </xsl:when>
                <xsl:otherwise>
                  <p>
                    <xsl:value-of select="'No information'" />
                  </p>
                </xsl:otherwise>
              </xsl:choose>

            </div>
          </text>

          <!-- When there are entries go ahead and process -->
          <xsl:choose>
            <xsl:when test="cda:entry">
              <!-- use predefined key that uses a list of templates to suppress in the file templates-to-suppress.xml -->
              <xsl:for-each select="cda:entry[cda:*[not(cda:templateId[key('templates-to-suppress-key', @root)])][not(cda:code/@code = '8462-4')]]">

                <xsl:apply-templates select="cda:*" mode="reference">
                  <xsl:with-param name="wrapping-elements">entry</xsl:with-param>
                </xsl:apply-templates>
                <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C15): a Result Observation
                     that carries a trigger code marker (@sdtc:valueSet on its code, value or a translation)
                     gets a section entry of its own, so its eICR trigger code flag travels with a
                     reference to the Observation that actually holds the code. Before, the flags of every
                     result in a Result Organizer were written on the organizer's (panel's) entry; the
                     entry-extension mode no longer descends into the organizer's components
                     (cda2fhir-fallback-templates.xslt), so each flag is emitted exactly once. The
                     organizer keeps its own entry above, flagged only for a marker on its own code.
                     eICR only, like the flag itself. The component observations already have bundle
                     entries (they are the panel's hasMember targets), so the reference resolves. -->
                <xsl:if test="$gvCurrentIg = 'eICR'">
                  <xsl:for-each
                    select="cda:organizer[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.1']/cda:component/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.2'][not(@nullFlavor)][cda:code[@sdtc:valueSet] or cda:code/cda:translation[@sdtc:valueSet] or cda:value[@sdtc:valueSet] or cda:value/cda:translation[@sdtc:valueSet]]">
                    <xsl:apply-templates select="." mode="reference">
                      <xsl:with-param name="wrapping-elements">entry</xsl:with-param>
                    </xsl:apply-templates>
                  </xsl:for-each>
                </xsl:if>
              </xsl:for-each>
            </xsl:when>
            <!-- When there are no entries and this is either a Problem Section or a Results Section, 
                            add a reference to the empty Condition or Lab Result Observation -->
            <xsl:otherwise>
              <!-- 20260803 Claude (CDAFHIR-012): gated on eICR to stay in step with the placeholder
                   creation above, which is now eICR-only - an ungated reference here would dangle. -->
              <xsl:choose>
                <!-- Add an empty condition here to satisfy IG constraint -->
                <xsl:when test="$gvCurrentIg = 'eICR' and cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.5.1']">
                  <entry>
                    <reference value="urn:uuid:{$vNodeExtraUUIDs/cda:extraNodes/cda:nodeCondition/@lcg:uuid}" />
                  </entry>
                </xsl:when>
                <xsl:when test="$gvCurrentIg = 'eICR' and cda:templateId[@root = '2.16.840.1.113883.10.20.22.2.3.1']">
                  <entry>
                    <reference value="urn:uuid:{$vNodeExtraUUIDs/cda:extraNodes/cda:nodeResult/@lcg:uuid}" />
                  </entry>
                </xsl:when>
              </xsl:choose>
            </xsl:otherwise>
          </xsl:choose>

          <!-- get triggers lower in the hierarchy skip wrappers like concern etc.-->
          <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B3): two exclusions added below,
               each for a statement that another code path already lists, which made the same entry
               reference appear twice in the section:
               - children of a Coverage Activity (22.4.60): its mode="reference" template
                 (cda2fhir-Coverage.xslt) already unwraps to the Policy Activity Coverage;
               - a Pregnancy Outcome (22.4.284) in the Pregnancy section (90767-5): the dedicated block
                 after this loop lists it. Outside that section this loop still lists it (R1.1 documents
                 carry the pregnancy observation in Social History).
               20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C3): the Supply Order (22.4.17)
               exclusion below now covers every mood that produces a MedicationRequest (INT, RQO, PRMS, PRP),
               not INT only, and uses the ancestor axis instead of a fixed ../../../ depth. -->
          <xsl:for-each
            select="descendant::cda:entryRelationship[descendant::cda:*/descendant::cda:*[3]]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.34'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.33'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.132'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.30'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.136'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.36'])]
            [not(preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.60'])]
            [not(current()/cda:code/@code = '90767-5' and cda:observation/cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.284')]
            [not(cda:*[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.17']][ancestor::cda:substanceAdministration[@moodCode = ('INT', 'RQO', 'PRMS', 'PRP')]])]
            [cda:*[not(cda:templateId[key('templates-to-suppress-key', @root)])]
            [not(cda:code/@code = '8462-4')]]">

            <xsl:apply-templates select="cda:*" mode="reference">
              <xsl:with-param name="wrapping-elements">entry</xsl:with-param>
            </xsl:apply-templates>
          </xsl:for-each>

          <!-- Pregnancy Outcome is contained in Pregnancy Status in CDA but not in FHIR (it has a focus of the related pregnancy observation instead) -->
          <xsl:if test="cda:code/@code = '90767-5'">
            <!-- 20261124 Claude (RT-B3): was "//", which searched the whole document, not this section -->
            <xsl:for-each select="descendant::cda:entryRelationship[cda:observation/cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.284']">
              <xsl:apply-templates select="cda:observation" mode="reference">
                <xsl:with-param name="wrapping-elements">entry</xsl:with-param>
              </xsl:apply-templates>
            </xsl:for-each>
          </xsl:if>

          <xsl:apply-templates select="cda:component/cda:section" />
        </section>
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>

  <xsl:template name="create-empty-result">
    <xsl:param name="pUUID" />
    <entry>
      <fullUrl value="urn:uuid:{$pUUID}" />
      <resource>
        <Observation xmlns="http://hl7.org/fhir">
          <meta>
            <profile value="http://hl7.org/fhir/us/core/StructureDefinition/us-core-observation-lab" />
          </meta>
          <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">
              <p>
                <b>No test reported</b>
              </p>
            </div>
          </text>
          <status value="final" />
          <category>
            <coding>
              <system value="http://terminology.hl7.org/CodeSystem/observation-category" />
              <code value="laboratory" />
              <display value="Laboratory" />
            </coding>
            <text value="Laboratory" />
          </category>
          <code>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="not-applicable" />
            </extension>
          </code>
          <subject>
            <reference value="urn:uuid:{cda:recordTarget/@lcg:uuid}" />
          </subject>
          <valueQuantity>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="not-applicable" />
            </extension>
          </valueQuantity>
        </Observation>
      </resource>
    </entry>
  </xsl:template>

  <xsl:template name="create-empty-condition">
    <xsl:param name="pUUID" />
    <entry>
      <fullUrl value="urn:uuid:{$pUUID}" />
      <resource>
        <Condition xmlns="http://hl7.org/fhir">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-condition" />
          </meta>
          <category>
            <coding>
              <system value="http://terminology.hl7.org/CodeSystem/condition-category" />
              <code value="problem-list-item" />
            </coding>
          </category>
          <code>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="not-applicable" />
            </extension>
          </code>
          <subject>
            <reference value="urn:uuid:{cda:recordTarget/@lcg:uuid}" />
          </subject>
        </Condition>
      </resource>
    </entry>
  </xsl:template>


</xsl:stylesheet>
