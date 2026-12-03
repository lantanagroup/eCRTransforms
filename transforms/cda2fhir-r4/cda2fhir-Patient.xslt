<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
    xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
    exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

    <xsl:template match="cda:recordTarget" mode="bundle-entry">
        <xsl:call-template name="create-bundle-entry" />

        <xsl:apply-templates select="cda:patientRole/cda:providerOrganization" mode="bundle-entry" />

        <!-- 20260727 Claude: Fix - create the Patient/RelatedPerson entries for Family History-style related subjects
             (section 2.16.840.1.113883.10.20.22.2.15). The mode="relatedPerson-entry" template in cda2fhir-RelatedPerson.xslt
             was never invoked from anywhere, so the Patient.link references emitted below were dangling.
             Guarded so it only runs once even when there are multiple recordTargets. -->
        <xsl:if test="not(preceding::cda:recordTarget)">
            <xsl:apply-templates select="//cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.15']" mode="relatedPerson-entry" />
        </xsl:if>
    </xsl:template>

    <xsl:template match="cda:recordTarget">
        <Patient>

            <!--MD: set meta profile based on Ig -->
            <xsl:choose>
                <xsl:when test="$gvCurrentIg = 'NA'">
                    <xsl:call-template name="add-meta" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:variable name="vProfileValue">
                        <xsl:call-template name="get-profile-for-ig">
                            <xsl:with-param name="pIg" select="$gvCurrentIg" />
                            <xsl:with-param name="pResource" select="'Patient'" />
                        </xsl:call-template>
                    </xsl:variable>
                    <xsl:choose>
                        <xsl:when test="$vProfileValue ne 'NA'">
                            <meta>
                                <profile>
                                    <xsl:attribute name="value">
                                        <xsl:value-of select="$vProfileValue" />
                                    </xsl:attribute>
                                </profile>
                            </meta>
                        </xsl:when>
                    </xsl:choose>
                </xsl:otherwise>
            </xsl:choose>

            <xsl:call-template name="generate-text-patient" />
            <xsl:call-template name="add-race-codes" />
            <xsl:call-template name="add-ethnicity-codes" />

            <xsl:call-template name="add-birthtime-extension" />
            <xsl:call-template name="add-birth-sex-extension" />
            <xsl:call-template name="add-birthplace-extension" />
            <xsl:call-template name="add-gender-identity-extension" />
            <xsl:call-template name="add-tribal-affiliation-extension" />
            <xsl:apply-templates select="cda:patientRole/cda:patient/cda:religiousAffiliationCode" mode="extension" />
            <xsl:apply-templates select="cda:patientRole/cda:id" />
            <xsl:apply-templates select="cda:patientRole/cda:patient/cda:id" />
            <xsl:apply-templates select="cda:patientRole/cda:patient/cda:name" />
            <xsl:apply-templates select="cda:patientRole/cda:telecom" />
            <xsl:apply-templates select="cda:patientRole/cda:patient/cda:administrativeGenderCode" />
            <xsl:apply-templates select="cda:patientRole/cda:patient/cda:birthTime" />

            <!-- Updating from ifs allowing both boolean and time - only one allowed
                Will check date first and use that otherwise will use boolean-->
            <!-- Update to handle nullFlavor -->
            <!-- 20260727 Claude: Fixes - (1) sdtc:deceasedInd with a nullFlavor (no @value) previously matched no branch and
                 emitted nothing; (2) sdtc:deceasedTime with neither @value nor nullFlavor previously passed an empty sequence
                 to lcg:cdaTS2date (runtime type error); restructured so every input shape produces a deceased[x] -->
            <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A18): eICR Vol 2 CONF:4527-403 allows
                 deceasedInd=false together with a null-flavored deceasedTime ("If sdtc:deceasedInd is false then
                 sdtc:deceasedTime SHALL NOT be present or sdtc:deceasedTime SHALL be @nullFlavor"). Because
                 deceasedTime was tested first, that shape gave deceasedDateTime with only a data-absent-reason,
                 which in FHIR says the patient HAS died (time unknown), and the explicit false was lost. The
                 new first branch gives deceasedBoolean false. All other shapes are unchanged, including
                 deceasedInd=true with a null-flavored time (deceasedDateTime carrying the reason). -->
            <xsl:choose>
                <xsl:when test="cda:patientRole/cda:patient/sdtc:deceasedInd/@value = 'false' and not(cda:patientRole/cda:patient/sdtc:deceasedTime[@value])">
                    <deceasedBoolean value="false" />
                </xsl:when>
                <xsl:when test="cda:patientRole/cda:patient/sdtc:deceasedTime[@nullFlavor]">
                    <deceasedDateTime>
                        <xsl:apply-templates select="cda:patientRole/cda:patient/sdtc:deceasedTime/@nullFlavor" mode="data-absent-reason-extension" />
                    </deceasedDateTime>
                </xsl:when>
                <xsl:when test="cda:patientRole/cda:patient/sdtc:deceasedTime[@value]">
                    <deceasedDateTime>
                        <xsl:attribute name="value" select="lcg:cdaTS2date(cda:patientRole/cda:patient/sdtc:deceasedTime[@value][1]/@value)" />
                    </deceasedDateTime>
                </xsl:when>
                <xsl:when test="cda:patientRole/cda:patient/sdtc:deceasedInd/@value">
                    <deceasedBoolean>
                        <xsl:attribute name="value" select="cda:patientRole/cda:patient/sdtc:deceasedInd/@value" />
                    </deceasedBoolean>
                </xsl:when>
                <xsl:when test="cda:patientRole/cda:patient/sdtc:deceasedInd[@nullFlavor]">
                    <deceasedBoolean>
                        <xsl:apply-templates select="cda:patientRole/cda:patient/sdtc:deceasedInd/@nullFlavor" mode="data-absent-reason-extension" />
                    </deceasedBoolean>
                </xsl:when>
                <xsl:when test="cda:patientRole/cda:patient">
                    <deceasedBoolean>
                        <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                            <valueCode value="unknown" />
                        </extension>
                    </deceasedBoolean>
                </xsl:when>
            </xsl:choose>
            <xsl:apply-templates select="cda:patientRole/cda:addr" />

            <xsl:choose>
                <xsl:when test="cda:patientRole/cda:patient/cda:maritalStatusCode">
                    <xsl:apply-templates select="cda:patientRole/cda:patient/cda:maritalStatusCode">
                        <xsl:with-param name="pElementName">maritalStatus</xsl:with-param>
                    </xsl:apply-templates>
                </xsl:when>
            </xsl:choose>

            <xsl:for-each select="cda:patientRole/cda:patient/cda:guardian">
                <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A19): guardian/code (the
                     kind of guardian: mother, father, power of attorney and so on) was never read. It is
                     added as further codings in the SAME relationship CodeableConcept, after the fixed
                     GUARD coding, because us-ph-patient makes contact.relationship 1..1 (a second
                     relationship element would fail). The generic code mapping builds the codings (code,
                     then any translations) and the original text; a null-flavored code, or one with no
                     @code, adds nothing. -->
                <xsl:variable name="vGuardianCode">
                    <xsl:apply-templates select="cda:code[@code][not(@nullFlavor)]">
                        <xsl:with-param name="pElementName">relationship</xsl:with-param>
                    </xsl:apply-templates>
                </xsl:variable>
                <contact>
                    <relationship>
                        <coding>
                            <system value="http://terminology.hl7.org/CodeSystem/v3-RoleClass" />
                            <code value="GUARD" />
                        </coding>
                        <xsl:copy-of select="$vGuardianCode/fhir:relationship/fhir:coding" />
                        <xsl:copy-of select="$vGuardianCode/fhir:relationship/fhir:text" />
                    </relationship>
                    <!-- 20260821 Claude (item 055, live part; policy refined by SG same day): a null-flavored
                         contact addr used to flow through the generic nullFlavor mapping into
                         <address> with DAR 'unknown', which us-ph-patient rejects (its contact DAR
                         slices are fixed to 'masked') - live in the two Flu refiner corpus documents.
                         SG's POLICY: a DAR 'masked' may only ever be a faithful translation of an
                         explicit MSK in the source CDA - the transform must never ADD one for data
                         that is merely absent. So addr nullFlavor='MSK' passes through the generic
                         mapping (MSK -> masked, which also matches the profile's fixed slice), and
                         every OTHER nullFlavor (NI etc.) is OMITTED. contact.address is 1..1 in the
                         profile, so the omission makes the validator flag the document -
                         DELIBERATELY: that error is the signal to take to the implementer whose
                         data is missing, not something to paper over.
                         Telecom and name are untouched: their existing filling puts the DAR on the
                         VALUE primitive inside them, where no fixed slice applies, and that passes. -->
                    <xsl:apply-templates select="cda:guardianPerson/cda:name" />
                    <xsl:apply-templates select="cda:telecom" />
                    <xsl:apply-templates select="cda:addr[not(@nullFlavor) or @nullFlavor = 'MSK']" />
                </contact>
            </xsl:for-each>

            <!-- SG 20240321: Add emergency contact -->
            <!-- 20260902 Claude (SG decision 2026-09-02, seen live in eICRTN2Scrubbed, which carries
                 FIVE byte-identical ECON participants): identical emergency contacts collapse to ONE,
                 the first in document order surviving - the contact analogue of the identifier
                 dedupe policy. Identity = everything the mapping emits (ids, person-name text,
                 telecom value/use, addr text/use), so two ECONs that would produce the same contact
                 collapse and any that differ in any mapped datum all survive. -->
            <xsl:for-each-group
                select="/cda:ClinicalDocument/cda:participant[@typeCode = 'IND']/cda:associatedEntity[@classCode = 'ECON']"
                group-by="string-join((for $vNode in (cda:id/@root, cda:id/@extension, cda:associatedPerson/cda:name//text()[normalize-space()], cda:telecom/@value, cda:telecom/@use, cda:addr//text()[normalize-space()], cda:addr/@use) return normalize-space($vNode)), '|')">
                <contact>
                    <relationship>
                        <coding>
                            <system value="http://terminology.hl7.org/CodeSystem/v2-0131" />
                            <code value="C" />
                        </coding>
                    </relationship>
                    <!-- 20260821 Claude (item 055): same rule as the guardian contact above -
                         MSK passes through (faithful masked), any other nullFlavor is omitted -->
                    <xsl:apply-templates select="cda:associatedPerson/cda:name" />
                    <xsl:apply-templates select="cda:telecom" />
                    <!-- 20260902 Claude (SG decision 2026-09-02, seen live in eICRTN2Scrubbed): an
                         emergency-contact participant with NO telecom/addr in the CDA is NOT wrong -
                         the CDA does not require them on an ECON participant (unlike the guardian,
                         where absence IS an implementer signal and no fallback is added). But
                         us-ph-patient makes contact.telecom 1..* and contact.address 1..1, so a
                         truly-absent one gets DARs on the LOWER-LEVEL primitives - the contact-level
                         DAR slices are fixed to 'masked', which the policy reserves for explicit MSK.
                         Probed on TN2 2026-09-02: the string parts (address line/city/state/
                         postalCode/country, telecom value) validate clean; the code parts with
                         REQUIRED bindings (telecom.system/use, address.use) cannot carry a bare DAR
                         without a "code is required from the value set" error, so per SG: 'use' is
                         dropped entirely, and telecom.system DEFAULTS to 'phone' (SG's revision,
                         same day, replacing a first-draft DAR that cost one binding error per
                         contact; a value-only telecom fails cpt-2 instead). The one asserted code
                         is SG's mapping decision, like the Composition.title constant.
                         A PRESENT-but-null-flavored telecom/addr keeps its item-055 handling. -->
                    <xsl:if test="not(cda:telecom[normalize-space(@value) or @nullFlavor])">
                        <telecom>
                            <system value="phone" />
                            <value>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </value>
                        </telecom>
                    </xsl:if>
                    <xsl:apply-templates select="cda:addr[not(@nullFlavor) or @nullFlavor = 'MSK']" />
                    <xsl:if test="not(cda:addr)">
                        <address>
                            <line>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </line>
                            <city>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </city>
                            <state>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </state>
                            <postalCode>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </postalCode>
                            <country>
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="unknown" />
                                </extension>
                            </country>
                        </address>
                    </xsl:if>
                </contact>
            </xsl:for-each-group>

            <!-- Communication:  TODO - add extension patient-proficiency modeCode -> proficieny.type, proficiency.level -->
            <!-- 20260821 Claude (item 054): the coding was emitted unconditionally, so a languageCommunication
                 with a missing, empty or null-flavored languageCode (seen in production data) produced
                 <code value=""/> - three validator errors per instance (empty code, ele-1, codeless Coding).
                 us-ph-patient constrains this element hard (measured against 2.1.2): communication is 1..*,
                 language is 1..1, and the dataAbsentReason slice on language FIXES its code to 'masked' -
                 any other DAR code fails _DT_Fixed_Wrong and un-matches the whole Patient profile. So:
                 a real code is emitted normalize-space'd (the item-047 shape); a languageCommunication
                 with no usable code is skipped; a languageCode explicitly marked MSK becomes DAR 'masked'
                 (the one DAR value the profile permits, and a FAITHFUL TRANSLATION of the source's own MSK -
                 kept on SG's refinement 2026-08-21: masked may carry through from the CDA, it may just
                 never be ADDED where the source had no MSK); and when NOTHING remains - every
                 languageCommunication unusable, or the CDA carries none at all (the profile-required-element
                 case SG raised) - one communication is emitted so communication 1..* always holds,
                 carrying a coding whose CODE primitive holds a data-absent-reason extension (SG's
                 decision 2026-08-24, replacing the earlier 'en' default - seen live in a TN eICR whose
                 languageCode is nullFlavor UNK). The nullFlavor, when present, is translated by the
                 generic data-absent-reason-extension mapping (UNK -> unknown, ASKU -> asked-unknown, ...);
                 no languageCommunication at all -> 'unknown'. The DAR sits on coding.code - NOT on
                 language itself, where the profile's fixed slice would force 'masked' - so the only
                 validator consequence is a warning that no code was provided for the extensible binding.
                 (MSK never reaches this fallback: an MSK entry is 'usable' above and keeps its
                 language-level DAR 'masked', the shape the profile's own slice describes.)
                 preferred is only emitted when preferenceInd carries an actual value - it used to emit
                 <preferred value=""/> (an invalid boolean) for a null-flavored preferenceInd. -->
            <xsl:variable name="vUsableLanguageComms" select="cda:patientRole/cda:patient/cda:languageCommunication[normalize-space(cda:languageCode/@code) or cda:languageCode/@nullFlavor = 'MSK']" />
            <xsl:for-each select="$vUsableLanguageComms">
                <communication>
                    <language>
                        <xsl:choose>
                            <xsl:when test="normalize-space(cda:languageCode/@code)">
                                <coding>
                                    <!-- Hard coding system because it's not in CDA -->
                                    <system value="urn:ietf:bcp:47" />
                                    <!-- eng is not allowed in FHIR - map to en -->
                                    <xsl:choose>
                                        <xsl:when test="normalize-space(cda:languageCode/@code) = 'eng'">
                                            <code value="en" />
                                        </xsl:when>
                                        <xsl:otherwise>
                                            <code value="{normalize-space(cda:languageCode/@code)}" />
                                        </xsl:otherwise>
                                    </xsl:choose>
                                </coding>
                            </xsl:when>
                            <xsl:otherwise>
                                <!-- MSK - the one DAR code the profile permits here, and the honest one -->
                                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                    <valueCode value="masked" />
                                </extension>
                            </xsl:otherwise>
                        </xsl:choose>
                    </language>
                    <xsl:if test="cda:preferenceInd/@value">
                        <preferred>
                            <xsl:attribute name="value" select="cda:preferenceInd/@value" />
                        </preferred>
                    </xsl:if>
                </communication>
            </xsl:for-each>
            <xsl:if test="not($vUsableLanguageComms)">
                <!-- communication is 1..* in us-ph-patient, so absence must still produce one entry.
                     SG decision 2026-08-24: a DAR on the coding's CODE primitive (not on language,
                     whose fixed slice only permits 'masked'), translating the source nullFlavor when
                     one is present and defaulting to 'unknown' when the CDA has no
                     languageCommunication at all. Replaces the earlier 'en' default. -->
                <communication>
                    <language>
                        <coding>
                            <code>
                                <xsl:choose>
                                    <xsl:when test="cda:patientRole/cda:patient/cda:languageCommunication/cda:languageCode/@nullFlavor">
                                        <xsl:apply-templates select="(cda:patientRole/cda:patient/cda:languageCommunication/cda:languageCode/@nullFlavor)[1]" mode="data-absent-reason-extension" />
                                    </xsl:when>
                                    <xsl:otherwise>
                                        <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                                            <valueCode value="unknown" />
                                        </extension>
                                    </xsl:otherwise>
                                </xsl:choose>
                            </code>
                        </coding>
                    </language>
                </communication>
            </xsl:if>

            <!-- managingOrganization -->
            <xsl:if test="cda:patientRole/cda:providerOrganization">
                <managingOrganization>
                    <reference value="urn:uuid:{cda:patientRole/cda:providerOrganization/@lcg:uuid}" />
                </managingOrganization>
            </xsl:if>

            <!-- link (related Patient or RelatedPerson) -->
            <!-- 20260727 Claude: REMOVED (SG approved) - a seealso link previously pointed from the record patient to the
                 Family History-style related subjects' RelatedPerson resources. Patient.link is defined as concerning the
                 "same actual person", so linking the record patient to a *different* person's RelatedPerson was semantically
                 incorrect (and originally also malformed/dangling). The related subjects' Patient/RelatedPerson entries are
                 still created via mode="relatedPerson-entry" (invoked from the bundle-entry template above), and each
                 related subject's own Patient carries the proper seealso link to its RelatedPerson - see
                 cda2fhir-RelatedPerson.xslt. -->
        </Patient>
    </xsl:template>

    <xsl:template name="add-race-codes">
        <!-- Race -->
        <xsl:if test="cda:patientRole/cda:patient/cda:raceCode or cda:patientRole/cda:patient/sdtc:raceCode">
            <extension url="http://hl7.org/fhir/us/core/StructureDefinition/us-core-race">

                <xsl:for-each select="cda:patientRole/cda:patient/cda:raceCode">
                    <xsl:variable name="code">
                        <xsl:choose>
                            <xsl:when test="@nullFlavor">
                                <xsl:value-of select="@nullFlavor" />
                            </xsl:when>
                            <xsl:otherwise>
                                <xsl:value-of select="@code" />
                            </xsl:otherwise>
                        </xsl:choose>
                    </xsl:variable>
                    <!-- 20260727 Claude: removed unused $text variable (computed but never referenced) -->
                    <xsl:variable name="codeSystemUri">
                        <xsl:choose>
                            <xsl:when test="@nullFlavor">
                                <xsl:text>http://terminology.hl7.org/CodeSystem/v3-NullFlavor</xsl:text>
                            </xsl:when>
                            <xsl:otherwise>
                                <xsl:text>urn:oid:2.16.840.1.113883.6.238</xsl:text>
                            </xsl:otherwise>
                        </xsl:choose>
                    </xsl:variable>

                    <extension url="ombCategory">
                        <valueCoding>
                            <system value="{$codeSystemUri}" />
                            <!-- 20260727 Claude: Fix - the us-core-race ombCategory slice only allows the five OMB codes
                                 plus UNK/ASKU; previously only NI was remapped, so other nullFlavors (OTH, MSK, NAV, ...)
                                 passed through as invalid codings -->
                            <xsl:choose>
                                <xsl:when test="@nullFlavor = 'ASKU'">
                                    <code value="ASKU" />
                                </xsl:when>
                                <xsl:when test="@nullFlavor">
                                    <code value="UNK" />
                                </xsl:when>
                                <xsl:otherwise>
                                    <code value="{$code}" />
                                </xsl:otherwise>
                            </xsl:choose>
                            <xsl:if test="@displayName">
                                <display>
                                    <xsl:attribute name="value">
                                        <xsl:apply-templates select="@displayName" />
                                    </xsl:attribute>
                                </display>
                            </xsl:if>
                        </valueCoding>
                    </extension>
                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:patient/sdtc:raceCode[not(@nullFlavor)]">
                    <!-- 20260727 Claude: removed unused $text variable (computed but never referenced) -->
                    <xsl:variable name="code">
                        <xsl:choose>
                            <xsl:when test="@nullFlavor">
                                <xsl:value-of select="@nullFlavor" />
                            </xsl:when>
                            <xsl:otherwise>
                                <xsl:value-of select="@code" />
                            </xsl:otherwise>
                        </xsl:choose>
                    </xsl:variable>
                    <xsl:variable name="codeSystemUri">
                        <xsl:choose>
                            <xsl:when test="@nullFlavor">
                                <xsl:text>http://terminology.hl7.org/CodeSystem/v3-NullFlavor</xsl:text>
                            </xsl:when>
                            <xsl:otherwise>
                                <xsl:text>urn:oid:2.16.840.1.113883.6.238</xsl:text>
                            </xsl:otherwise>
                        </xsl:choose>
                    </xsl:variable>
                    <xsl:choose>
                        <!--For file OMB category race code must use extension ombCategory -->
                        <xsl:when test="$code = '1002-5' or $code = '2028-9' or $code = '2054-5' or $code = '2076-8' or $code = '2106-3'">
                            <extension url="ombCategory">
                                <valueCoding>
                                    <system value="{$codeSystemUri}" />
                                    <code value="{$code}" />

                                    <xsl:if test="@displayName">
                                        <display>
                                            <xsl:attribute name="value">
                                                <xsl:apply-templates select="@displayName" />
                                            </xsl:attribute>
                                        </display>
                                    </xsl:if>
                                </valueCoding>
                            </extension>
                        </xsl:when>
                        <xsl:otherwise>
                            <extension url="detailed">
                                <valueCoding>
                                    <system value="{$codeSystemUri}" />
                                    <code value="{$code}" />
                                    <xsl:if test="@displayName">
                                        <display>
                                            <xsl:attribute name="value">
                                                <xsl:apply-templates select="@displayName" />
                                            </xsl:attribute>
                                        </display>
                                    </xsl:if>
                                </valueCoding>
                            </extension>
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:for-each>

                <!--MD: if patient has more than one race set the text as Mixed  -->
                <!-- 20260727 Claude: Fixes - (1) valueString was "'Mixed'" with the quote characters inside the attribute;
                     (2) "Mixed" fired whenever ANY sdtc:raceCode existed, not when more than one race is recorded: only
                     distinct OMB category codes count as separate races - a detailed code alongside its OMB category
                     (e.g. White + European) is one race, not mixed; (3) the fallback could emit an empty valueString when
                     raceCode had a code but no displayName (us-core-race requires a non-empty text); (4) replaced
                     document-wide //cda:patientRole paths with context-relative ones -->
                <xsl:variable name="vOmbRaceCodes"
                    select="distinct-values((cda:patientRole/cda:patient/cda:raceCode[not(@nullFlavor)]/@code, cda:patientRole/cda:patient/sdtc:raceCode[@code = ('1002-5', '2028-9', '2054-5', '2076-8', '2106-3')]/@code))" />
                <xsl:variable name="vDetailedRaceCodes"
                    select="cda:patientRole/cda:patient/sdtc:raceCode[not(@nullFlavor)][not(@code = ('1002-5', '2028-9', '2054-5', '2076-8', '2106-3'))]" />
                <extension url="text">
                    <xsl:choose>
                        <!-- 20261203 Claude (SG decision 2026-12-03): several OMB categories used to give the word
                             "Mixed"; the text is now their names joined with commas (one category: its name). -->
                        <xsl:when test="count($vOmbRaceCodes) > 0">
                            <xsl:variable name="vPatient" select="cda:patientRole/cda:patient" />
                            <!-- @displayName goes through its own template, as before, so a display listed in
                                 code-display-mapping.xml is still replaced by the mapped text -->
                            <xsl:variable name="vOmbRaceNames" as="xs:string*">
                                <xsl:for-each select="$vOmbRaceCodes">
                                    <xsl:variable name="vCode" select="." />
                                    <xsl:variable name="vRace" select="($vPatient/cda:raceCode[not(@nullFlavor)] | $vPatient/sdtc:raceCode[not(@nullFlavor)])[@code = $vCode][1]" />
                                    <xsl:variable name="vName">
                                        <xsl:choose>
                                            <xsl:when test="$vRace/@displayName">
                                                <xsl:apply-templates select="$vRace/@displayName" />
                                            </xsl:when>
                                            <xsl:otherwise>
                                                <xsl:value-of select="$vCode" />
                                            </xsl:otherwise>
                                        </xsl:choose>
                                    </xsl:variable>
                                    <xsl:sequence select="string($vName)" />
                                </xsl:for-each>
                            </xsl:variable>
                            <valueString value="{string-join($vOmbRaceNames, ', ')}" />
                        </xsl:when>
                        <xsl:when test="count($vDetailedRaceCodes) > 0">
                            <valueString value="{string-join($vDetailedRaceCodes/(if (@displayName) then @displayName else @code), ', ')}" />
                        </xsl:when>
                        <xsl:when test="cda:patientRole/cda:patient/cda:raceCode/@nullFlavor | cda:patientRole/cda:patient/sdtc:raceCode/@nullFlavor">
                            <!-- 20261203 Claude (SG decision 2026-12-03): readable name of the nullFlavor, not its mnemonic -->
                            <valueString value="{lcg:fcnMapNullFlavor(string((cda:patientRole/cda:patient/cda:raceCode/@nullFlavor | cda:patientRole/cda:patient/sdtc:raceCode/@nullFlavor)[1]))}" />
                        </xsl:when>
                        <xsl:otherwise>
                            <valueString value="Unknown" />
                        </xsl:otherwise>
                    </xsl:choose>
                </extension>
            </extension>
        </xsl:if>
    </xsl:template>

    <xsl:template name="add-ethnicity-codes">
        <!-- Ethnicity -->
        <xsl:if test="cda:patientRole/cda:patient/cda:ethnicGroupCode or cda:patientRole/cda:patient/sdtc:ethnicGroupCode">
            <extension url="http://hl7.org/fhir/us/core/StructureDefinition/us-core-ethnicity">
                <xsl:for-each select="cda:patientRole/cda:patient/cda:ethnicGroupCode">

                    <xsl:choose>
                        <xsl:when test="@nullFlavor">
                            <extension url="ombCategory">
                                <valueCoding>
                                    <xsl:apply-templates select="@nullFlavor" mode="data-absent-reason-extension" />
                                </valueCoding>
                            </extension>
                        </xsl:when>
                        <!-- Check to make sure there is a valid ethnicGroupCode (there are only 2 valid codes here) -->
                        <xsl:when test="@code = '2135-2' or @code = '2186-5'">
                            <extension url="ombCategory">
                                <valueCoding>
                                    <system value="urn:oid:2.16.840.1.113883.6.238" />
                                    <code value="{@code}" />
                                    <xsl:if test="@displayName">
                                        <display>
                                            <xsl:attribute name="value">
                                                <xsl:apply-templates select="@displayName" />
                                            </xsl:attribute>
                                        </display>
                                    </xsl:if>
                                </valueCoding>
                            </extension>
                        </xsl:when>
                        <!--<xsl:otherwise>
                                    <system value="urn:oid:2.16.840.1.113883.6.238" />
                                    <code value="{@code}" />
                                </xsl:otherwise>-->
                    </xsl:choose>

                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:patient/sdtc:ethnicGroupCode">
                    <xsl:choose>
                        <xsl:when test="@nullFlavor" />
                        <xsl:when test="key('detailed-ethnicity-codes-key', @code)">
                            <extension url="detailed">
                                <valueCoding>
                                    <system value="urn:oid:2.16.840.1.113883.6.238" />
                                    <code value="{@code}" />
                                    <xsl:if test="@displayName">
                                        <display>
                                            <xsl:attribute name="value">
                                                <xsl:apply-templates select="@displayName" />
                                            </xsl:attribute>
                                        </display>
                                    </xsl:if>
                                </valueCoding>
                            </extension>
                        </xsl:when>
                        <xsl:otherwise>
                            <!-- 20260727 Claude: Fix - codes not found in detailed-ethnicity-codes.xml were previously
                                 dropped with no trace; now flagged so missing table entries are visible -->
                            <xsl:comment>WARNING: sdtc:ethnicGroupCode <xsl:value-of select="@code" /> not in detailed-ethnicity-codes.xml - not mapped to detailed ethnicity</xsl:comment>
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:for-each>

                <xsl:variable name="vOMBText">
                    <xsl:choose>
                        <xsl:when test="cda:patientRole/cda:patient/cda:ethnicGroupCode/@displayName">
                            <xsl:value-of select="cda:patientRole/cda:patient/cda:ethnicGroupCode/@displayName" />
                        </xsl:when>
                        <xsl:when test="cda:patientRole/cda:patient/cda:ethnicGroupCode/@nullFlavor">
                            <xsl:value-of select="lcg:fcnMapNullFlavor(string(cda:patientRole/cda:patient/cda:ethnicGroupCode[1]/@nullFlavor))" />
                        </xsl:when>
                        <xsl:otherwise>
                            <xsl:value-of select="cda:patientRole/cda:patient/cda:ethnicGroupCode/@code" />
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:variable>
                <xsl:variable name="vDetailedText">
                    <xsl:choose>
                        <xsl:when test="cda:patientRole/cda:patient/sdtc:ethnicGroupCode/@displayName">
                            <xsl:value-of select="cda:patientRole/cda:patient/sdtc:ethnicGroupCode/@displayName" separator=", " />
                        </xsl:when>
                        <xsl:when test="cda:patientRole/cda:patient/sdtc:ethnicGroupCode[1]/@nullFlavor">
                            <!-- 20260727 Claude: Fix - path selected the nonexistent sdtc:patient element, so this branch
                                 always produced an empty string -->
                            <xsl:value-of select="lcg:fcnMapNullFlavor(string(cda:patientRole/cda:patient/sdtc:ethnicGroupCode[1]/@nullFlavor))" />
                        </xsl:when>
                        <xsl:otherwise>
                            <xsl:value-of select="cda:patientRole/cda:patient/sdtc:ethnicGroupCode/@code" separator=", " />
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:variable>

                <extension url="text">
                    <xsl:choose>
                        <!-- 20261203 Claude (SG decision 2026-12-03): null flavors appear by their readable name, and
                             the same text is not written twice (both codes null-flavored used to give "ASKU, ASKU"). -->
                        <xsl:when test="string-length($vOMBText) > 0 and string($vOMBText) = string($vDetailedText)">
                            <valueString value="{$vOMBText}" />
                        </xsl:when>
                        <xsl:when test="string-length($vOMBText) > 0 and string-length($vDetailedText) > 0">
                            <valueString value="{concat($vOMBText, ', ', $vDetailedText)}" />
                        </xsl:when>
                        <xsl:when test="string-length($vOMBText) > 0">
                            <valueString value="{$vOMBText}" />
                        </xsl:when>
                        <xsl:when test="string-length($vDetailedText) > 0">
                            <valueString value="{$vDetailedText}" />
                        </xsl:when>
                        <xsl:otherwise>
                            <!-- 20260727 Claude: Fix - previously the wrapper extension was emitted with no value at all
                                 when both text variables were empty (invalid FHIR extension; us-core-ethnicity requires text) -->
                            <valueString value="Unknown" />
                        </xsl:otherwise>
                    </xsl:choose>
                </extension>

            </extension>
        </xsl:if>
    </xsl:template>


    <xsl:template name="add-birthtime-extension">
        <xsl:for-each select="cda:patientRole/cda:patient/cda:birthTime[string-length(@value) > 8]">
            <extension url="http://hl7.org/fhir/StructureDefinition/patient-birthTime">
                <valueDateTime value="{lcg:cdaTS2date(@value)}" />
            </extension>
        </xsl:for-each>
    </xsl:template>

    <xsl:template name="add-birth-sex-extension">
        <!-- 20260727 Claude: Fixes - (1) exclude observations recorded about a related subject (e.g. inside a family
             history organizer), which previously would have been attributed to the patient; (2) us-core-birthsex is 0..1,
             so only the first matching observation is used (previously one extension per observation) -->
        <xsl:for-each select="(/cda:ClinicalDocument/descendant::cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.200'][not(ancestor::*[cda:subject/cda:relatedSubject])])[1]">
            <extension url="http://hl7.org/fhir/us/core/StructureDefinition/us-core-birthsex">
                <xsl:choose>
                    <xsl:when test="cda:value/@code">
                        <valueCode value="{cda:value/@code}" />
                    </xsl:when>
                    <xsl:otherwise>
                        <valueCode value="UNK" />
                    </xsl:otherwise>
                </xsl:choose>
            </extension>
        </xsl:for-each>
    </xsl:template>

    <!-- birthplace -->
    <xsl:template name="add-birthplace-extension">
        <!-- 20260727 Claude: Fixes - (1) $vName previously selected cda:name AND its child elements, so any name with
             children had its text included twice; (2) a place with a name but no addr previously emitted an empty
             patient-birthPlace extension (invalid FHIR) - the name-only case now emits a valueAddress with just text -->
        <xsl:variable name="vName">
            <xsl:value-of select="normalize-space(string-join(cda:patientRole/cda:patient/cda:birthplace/cda:place/cda:name, ' '))" />
        </xsl:variable>
        <xsl:for-each select="cda:patientRole/cda:patient/cda:birthplace/cda:place">
            <xsl:choose>
                <xsl:when test="cda:addr[* or @nullFlavor]">
                    <extension url="http://hl7.org/fhir/StructureDefinition/patient-birthPlace">
                        <xsl:apply-templates select="cda:addr">
                            <xsl:with-param name="pElementName" select="'valueAddress'" />
                            <xsl:with-param name="pExtraText" select="$vName" />
                        </xsl:apply-templates>
                    </extension>
                </xsl:when>
                <xsl:when test="string-length($vName) > 0">
                    <extension url="http://hl7.org/fhir/StructureDefinition/patient-birthPlace">
                        <valueAddress>
                            <text value="{$vName}" />
                        </valueAddress>
                    </extension>
                </xsl:when>
            </xsl:choose>
        </xsl:for-each>
    </xsl:template>

    <xsl:template name="add-gender-identity-extension">
        <!-- 20260727 Claude: Fixes - (1) exclude observations recorded about a related subject; (2) require cda:value
             (previously an observation without a value produced an empty sub-extension, which is invalid FHIR); (3) the
             period sub-extension is only emitted when the effectiveTime has content (previously an empty extension);
             (4) the eCR us-ph extension URL is only used for eICR/RR - other documents get the standard
             patient-genderIdentity extension (plain valueCodeableConcept), mirroring the fhir2cda direction -->
        <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A17): the template requires the value to be
             xsi:type CD (CONF:4515-1223). A value of any other type is a source defect, and it is not this
             transform's job to repair it, but the output must still be valid FHIR. A string value used to give
             valueCodeableConcept with a value attribute, and a value with no xsi:type an empty value sub-extension.
             The extension is now written only when the value is coded: CD, and also CE, CV or CO, which the coded
             value mapping already turns into a valid CodeableConcept. For anything else the whole extension is left
             out (its value part is 1..1) and a WARNING comment says why. -->
        <xsl:for-each select="/cda:ClinicalDocument/descendant::cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.34.3.45'][not(ancestor::*[cda:subject/cda:relatedSubject])][cda:value]">
            <xsl:choose>
                <xsl:when test="not(cda:value[1]/@xsi:type = ('CD', 'CE', 'CV', 'CO'))">
                    <xsl:comment>
                        <xsl:text>WARNING: gender identity extension not written: the Gender Identity Observation value is </xsl:text>
                        <xsl:value-of select="if (cda:value[1]/@xsi:type) then concat('xsi:type=&quot;', cda:value[1]/@xsi:type, '&quot;') else 'without xsi:type'" />
                        <xsl:text>, and the template requires xsi:type="CD"</xsl:text>
                    </xsl:comment>
                </xsl:when>
                <xsl:when test="$gvCurrentIg = 'eICR' or $gvCurrentIg = 'RR'">
                    <extension url="http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-genderidentity-extension">
                        <extension url="value">
                            <xsl:apply-templates select="cda:value">
                                <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
                            </xsl:apply-templates>
                        </extension>
                        <xsl:if test="cda:effectiveTime[@value or cda:low or cda:high]">
                            <extension url="period">
                                <xsl:apply-templates select="cda:effectiveTime" mode="period">
                                    <xsl:with-param name="pElementName">valuePeriod</xsl:with-param>
                                </xsl:apply-templates>
                            </extension>
                        </xsl:if>
                    </extension>
                </xsl:when>
                <xsl:otherwise>
                    <extension url="http://hl7.org/fhir/StructureDefinition/patient-genderIdentity">
                        <xsl:apply-templates select="cda:value">
                            <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
                        </xsl:apply-templates>
                    </extension>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:for-each>
    </xsl:template>

    <!-- TEMPLATE: US Public Health Tribal Affiliation Extension -->
    <xsl:template name="add-tribal-affiliation-extension">
        <!-- 20260727 Claude: Fixes - (1) exclude observations recorded about a related subject; (2) require cda:code
             (TribeName) so an empty sub-extension is never emitted; (3) EnrolledTribeMember only emitted when a boolean
             value is present (previously a missing or non-BL value produced an empty sub-extension, invalid FHIR) -->
        <xsl:for-each select="//cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.3.48'][not(ancestor::*[cda:subject/cda:relatedSubject])][cda:code]">
            <xsl:comment>US Public Health Tribal Affiliation Extension</xsl:comment>
            <extension url="http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-tribal-affiliation-extension">
                <extension url="TribeName">
                    <xsl:apply-templates select="cda:code">
                        <xsl:with-param name="pElementName" select="'valueCoding'" />
                        <xsl:with-param name="pIncludeCoding" select="false()" />
                    </xsl:apply-templates>
                </extension>
                <xsl:if test="cda:value[@xsi:type = 'BL'][@value]">
                    <extension url="EnrolledTribeMember">
                        <xsl:apply-templates select="cda:value">
                            <xsl:with-param name="pElementName" select="'valueBoolean'" />
                        </xsl:apply-templates>
                    </extension>
                </xsl:if>
            </extension>
        </xsl:for-each>
    </xsl:template>

    <xsl:template name="generate-text-patient">
        <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">
                <xsl:for-each select="cda:patientRole/cda:patient/cda:name[not(@nullFlavor)]">
                    <xsl:choose>
                        <xsl:when test="position() = 1">
                            <h1><xsl:value-of select="cda:family" />, <xsl:value-of select="cda:given" /></h1>
                        </xsl:when>
                        <xsl:otherwise>
                            <p>Alternate name: <xsl:value-of select="cda:family" />, <xsl:value-of select="cda:given" /></p>
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:telecom[not(@nullFlavor)]">
                    <p>Telecom: <xsl:value-of select="@value" /></p>
                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:addr[not(@nullFlavor)]">
                    <p>
                        <xsl:text>Address: </xsl:text>
                        <xsl:for-each select="* | text()">
                            <xsl:value-of select="." />
                            <xsl:if test="not(position() = last())">
                                <br />
                            </xsl:if>
                        </xsl:for-each>
                    </p>
                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:patient/cda:administrativeGenderCode[not(@nullFlavor)]">
                    <p>Gender: <xsl:value-of select="@code" /></p>
                </xsl:for-each>
                <xsl:for-each select="cda:patientRole/cda:patient/cda:birthTime[not(@nullFlavor)]">
                    <p>Birthdate: <xsl:value-of select="lcg:cdaTS2date(@value)" /></p>
                </xsl:for-each>
                <!-- communication -->
                <xsl:for-each select="cda:patientRole/cda:patient/cda:languageCommunication/cda:languageCode[not(@nullFlavor)]">
                    <p>Language: <xsl:value-of select="@code" /></p>
                </xsl:for-each>
            </div>
        </text>
    </xsl:template>


</xsl:stylesheet>
