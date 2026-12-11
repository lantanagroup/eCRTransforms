<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
    xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
    xmlns:b64="https://github.com/ilyakharlamov/xslt_base64" version="2.0" exclude-result-prefixes="lcg cda fhir xs xsi sdtc xhtml b64">

    <xsl:param name="template-profile-mapping-file">../template-profile-mapping.xml</xsl:param>
    <xsl:param name="participant-profile-mapping-file">../participant-profile-mapping.xml</xsl:param>
    <xsl:param name="template-subprofile-mapping-file">../template-subprofile-mapping.xml</xsl:param>
    <xsl:param name="lab-obs-status-mapping-file">../lab-obs-status-mapping.xml</xsl:param>
    <xsl:param name="lab-status-mapping-file">../lab-status-mapping.xml</xsl:param>
    <xsl:param name="result-status-mapping-file">../result-status-mapping.xml</xsl:param>
    <xsl:param name="medication-status-mapping-file">../medication-status-mapping.xml</xsl:param>
    <xsl:param name="immunization-status-mapping-file">../immunization-status-mapping.xml</xsl:param>
    <xsl:param name="specimen-status-mapping-file">../specimen-status-mapping.xml</xsl:param>
    <xsl:param name="code-display-mapping-file">../code-display-mapping.xml</xsl:param>
    <xsl:param name="vital-sign-codes-file">../vital-sign-codes.xml</xsl:param>
    <xsl:param name="oid-uri-mapping-file">../oid-uri-mapping-r4.xml</xsl:param>
    <xsl:param name="detailed-ethnicity-codes-file">../detailed-ethnicity-codes.xml</xsl:param>

    <!-- File listing the templates that are suppressed because they are not full resources in FHIR (extensions, components, data elements, etc.) -->
    <xsl:param name="templates-to-suppress-file">../templates-to-suppress.xml</xsl:param>

    <xsl:variable name="template-profile-mapping" select="document($template-profile-mapping-file)/mapping" />
    <xsl:variable name="participant-profile-mapping" select="document($participant-profile-mapping-file)/mapping" />
    <xsl:variable name="template-subprofile-mapping" select="document($template-subprofile-mapping-file)/mapping" />
    <xsl:variable name="lab-status-mapping" select="document($lab-status-mapping-file)/mapping" />
    <xsl:variable name="result-status-mapping" select="document($result-status-mapping-file)/mapping" />
    <xsl:variable name="medication-status-mapping" select="document($medication-status-mapping-file)/mapping" />
    <xsl:variable name="immunization-status-mapping" select="document($immunization-status-mapping-file)/mapping" />
    <xsl:variable name="specimen-status-mapping" select="document($specimen-status-mapping-file)/mapping" />
    <xsl:variable name="lab-obs-status-mapping" select="document($lab-obs-status-mapping-file)/mapping" />
    <xsl:variable name="code-display-mapping" select="document($code-display-mapping-file)/mapping" />
    <xsl:variable name="vital-sign-codes" select="document($vital-sign-codes-file)/mapping/map" />
    <xsl:variable name="oid-uri-mapping" select="document($oid-uri-mapping-file)/mapping/map" />
    <xsl:variable name="detailed-ethnicity-codes" select="document($detailed-ethnicity-codes-file)/codes/detailedEthnicity" />
    <!-- Variable with the list of all the templates that are suppressed because they are not full resources in FHIR (extensions, components, data elements, etc.) -->
    <xsl:variable name="templates-to-suppress" select="document($templates-to-suppress-file)/templatesToSuppress" />

    <xsl:variable name="gvCurrentIg">
        <xsl:apply-templates select="/" mode="currentIg" />
    </xsl:variable>

    <xsl:key name="referenced-acts" match="cda:*[not(cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.122'])]" use="cda:id/@root" />

    <!-- Key to match templates that are suppresed because they are not full resources in FHIR (extension, components, data elements, etc.) -->
    <xsl:key name="templates-to-suppress-key" match="$templates-to-suppress" use="templateToSuppress/@templateIdRoot" />
    
    <!-- Key for oid uri mapping -->
    <xsl:key name="oid-uri-mapping-key" match="$oid-uri-mapping" use="@oid" />
    
    <!-- Key for vital sign codes -->
    <xsl:key name="vital-sign-codes-key" match="$vital-sign-codes" use="@code" />
    
    <!-- Key for detailed ethnicity codes -->
    <xsl:key name="detailed-ethnicity-codes-key" match="$detailed-ethnicity-codes" use="@code" />
    
    <!-- Key to get all referenced text in section/text to speed up processing of matching references that reach back into section text -->
    <xsl:key name="text-reference-key" match="//cda:section/cda:text//*[@ID]" use="@ID" />

    <!-- use predefined key that uses a list of templates to suppress in the file templates-to-suppress.xml -->
    <xsl:template match="cda:*[cda:templateId[key('templates-to-suppress-key', @root)]]" mode="bundle-entry" />

    <!-- TEMPLATE: Create the bundle entry -->
    <xsl:template name="create-bundle-entry">
        <!-- MD: do not create entry for Diastolic Blood Pressure, since it has been created
        with systolic blood pressure -->
        <xsl:choose>
            <!-- 20261124 Claude (RT-B19): ... unless it has no systolic to be created with -->
            <xsl:when test="not(local-name(.) = 'observation' and ./cda:code/@code = '8462-4' and ./cda:code/@codeSystem = '2.16.840.1.113883.6.1') or lcg:bp-diastolic-is-unpaired(.)">
                <entry>
                    <fullUrl value="urn:uuid:{@lcg:uuid}" />
                    <resource>
                        <xsl:apply-templates select="." mode="#default" />
                    </resource>
                </entry>
            </xsl:when>
        </xsl:choose>
    </xsl:template>

    <!-- TEMPLATE: act reference -->
    <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.122']]" mode="reference">
        <xsl:param name="wrapping-elements" />
        <xsl:variable name="reference-id" select="cda:id" />

        <xsl:for-each select="key('referenced-acts', $reference-id/@root)">
            <xsl:variable name="vTemplateIdRoot" select="cda:templateId/@root" />
            <!-- Skip creating a reference for a suppressed template -->
            <xsl:if test="empty(key('templates-to-suppress-key', $vTemplateIdRoot))">
                <xsl:comment>
                <xsl:text>INFO: Found reference to </xsl:text>
                <xsl:text>&lt;id root=</xsl:text>
                <xsl:value-of select="cda:id/@root" />
                <xsl:if test="cda:id/@extention">
                    <xsl:text> extension=</xsl:text>
                    <xsl:value-of select="cda:id/@extension" />
                </xsl:if>
                <xsl:text>/&gt;</xsl:text>
            </xsl:comment>
                <xsl:choose>
                    <xsl:when test="$reference-id/@extension = cda:id/@extension">
                        <xsl:apply-templates select="." mode="reference">
                            <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
                        </xsl:apply-templates>
                    </xsl:when>
                    <xsl:when test="$reference-id[not(@extension)] and cda:id[not(@extension)]">
                        <xsl:apply-templates select="." mode="reference">
                            <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
                        </xsl:apply-templates>
                    </xsl:when>
                </xsl:choose>
            </xsl:if>
        </xsl:for-each>
    </xsl:template>

    <!-- TEMPLATE: convert elements to markdown string -->
    <xsl:template match="@* | node()" mode="markdown">
        <!-- TODO: Make this more intelligent -->
        <xsl:choose>
            <xsl:when test="@styleCode = 'Bold'">
                <xsl:text>**</xsl:text>
                <xsl:apply-templates select="*" mode="markdown" />
                <xsl:value-of select="text()" />
                <xsl:text>**</xsl:text>
                <xsl:if test="text()">
                    <xsl:text> </xsl:text>
                </xsl:if>
            </xsl:when>
            <xsl:otherwise>
                <xsl:apply-templates select="*" mode="markdown" />
                <xsl:if test="text()">
                    <xsl:value-of select="text()" />
                    <xsl:text> </xsl:text>
                </xsl:if>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <!-- TEMPLATE: Serialize XML -->
    <xsl:template match="*" mode="serialize">
        <xsl:text>&lt;</xsl:text>
        <xsl:value-of select="name()" />
        <xsl:apply-templates select="@*" mode="serialize" />
        <xsl:choose>
            <xsl:when test="node()">
                <xsl:text>&gt;</xsl:text>
                <xsl:apply-templates mode="serialize" />
                <xsl:text>&lt;/</xsl:text>
                <xsl:value-of select="name()" />
                <xsl:text>&gt;</xsl:text>
            </xsl:when>
            <xsl:otherwise>
                <xsl:text> /&gt;</xsl:text>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <!-- TEMPLATE: Catch LCG-specific add-ons that shouldn't be serialized -->
    <xsl:template match="@lcg:uuid | lcg:binary" mode="serialize" />

    <!-- TEMPLATE: Serialize XML -->
    <xsl:template match="@*" mode="serialize">
        <xsl:text> </xsl:text>
        <xsl:value-of select="name()" />
        <xsl:text>="</xsl:text>
        <xsl:value-of select="." />
        <xsl:text>"</xsl:text>
    </xsl:template>

    <!-- TEMPLATE: Serialize XML -->
    <xsl:template match="text()" mode="serialize">
        <xsl:value-of select="." />
    </xsl:template>

    <!-- TEMPLATE: Don't create entries for entry references -->
    <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.122']]" mode="bundle-entry" />

    <!-- TEMPLATE: Suppress any unknown clinical statements -->
    <xsl:template match="cda:*[cda:templateId]" mode="bundle-entry" priority="-1">
        <xsl:for-each select="cda:templateId">
            <xsl:comment>
                <xsl:text>WARNING: No template match for </xsl:text>
                <xsl:value-of select="@root" />
                <xsl:if test="@extension">
                    <xsl:text>: </xsl:text>
                    <xsl:value-of select="@extension" />
                </xsl:if>
            </xsl:comment>

            <!--<xsl:comment>
        <xsl:text>No template match for </xsl:text>
        <xsl:value-of select="@root" />
        <xsl:if test="@extension">
          <xsl:text>: </xsl:text>
          <xsl:value-of select="@extension" />
        </xsl:if>
      </xsl:comment>-->
        </xsl:for-each>
    </xsl:template>

    <!-- TEMPLATE: Adds meta tag to profile with the name of the profile to conform to
       Uses the template with mode="template2profile" which uses the file 
       imported at the top of this file with the template-profile-mapping -->
    <xsl:template name="add-meta">
        <xsl:variable name="profiles">
            <xsl:apply-templates select="cda:templateId" mode="template2profile" />
        </xsl:variable>
        <!--<xsl:if test="$profiles/fhir:profile or cda:confidentialityCode[not(@nullFlavor)]">-->
            
                <xsl:choose>
                    <xsl:when test="$profiles/fhir:profile">
                      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B2): the lookup writes one
                           profile per templateId that has a key, so two templateIds mapped to the same profile
                           (15.3.8 and 22.4.293:2018-04-01, both us-ph-pregnancy-status-observation) listed it twice.
                           A repeated profile is now dropped; every "CDA templateId" comment is kept. -->
                      <meta>
                        <xsl:for-each select="$profiles/node()">
                          <xsl:if test="not(self::fhir:profile[@value = preceding-sibling::fhir:profile/@value])">
                            <xsl:copy-of select="." />
                          </xsl:if>
                        </xsl:for-each>
                      </meta>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:comment>WARNING: No profiles found for any of the following templates:
                        <xsl:for-each select="cda:templateId">
                            <xsl:variable name="vTemplateURI" select="lcg:fcnGetTemplateURI(.)" />
                            <xsl:value-of select="$vTemplateURI" />
                        </xsl:for-each>
                    </xsl:comment>
                    </xsl:otherwise>
                </xsl:choose>
                <!-- This is R5 code -->
                <!--<xsl:if test="cda:confidentialityCode[not(@nullFlavor)]">
                    <security>
                        <system value="http://terminology.hl7.org/CodeSystem/v3-Confidentiality" />
                        <code value="{cda:confidentialityCode/@code}" />
                    </security>
                </xsl:if>-->
        <!--</xsl:if>-->
    </xsl:template>

    <!-- TEMPLATE: Uses the template to profile file imported at the top of this file to match template oids with their structureDefinition profile -->
    <xsl:template match="cda:templateId" mode="template2profile">
        <xsl:variable name="vTemplateURI" select="lcg:fcnGetTemplateURI(.)" />

        <!-- 20261124 Claude (SG decision 2026-11-24: "these transforms are only for eCR"): this used to skip the
             C-CDA on FHIR US-Realm-Header profile for eICR/RR documents by testing whether the templateURI
             CONTAINED '2.16.840.1.113883.10.20.22.1.1' (which also swallowed 22.1.15, re-trace finding RT-A6).
             The C-CDA on FHIR document keys are no longer in template-profile-mapping.xml at all, so the
             filter is gone and every document type is looked up the same way. -->
        <xsl:for-each select="$template-profile-mapping/map[@templateURI = $vTemplateURI]">
            <profile value="{@profileURI}" />
            <xsl:comment>CDA templateId: <xsl:value-of select="$vTemplateURI" /></xsl:comment>
        </xsl:for-each>
    </xsl:template>

    <!-- TEMPLATE: Adds name to "subprofile" (e.g. Observation.component that is mapped from a CDA template) -->
    <xsl:template name="comment-subprofile-name">
        <xsl:variable name="vName">
            <xsl:apply-templates select="cda:templateId" mode="template2subprofile" />
        </xsl:variable>
        <!-- 20261124 Claude (RT-B8): was test="$vName", which is always true for a temporary tree, so a
             template with no subprofile key wrote an EMPTY comment. Now no comment when no name is found. -->
        <xsl:if test="string-length(normalize-space($vName)) > 0">
            <xsl:comment>
        <xsl:apply-templates select="cda:templateId" mode="template2subprofile" />
      </xsl:comment>
        </xsl:if>
    </xsl:template>

    <!-- TEMPLATE: Uses the template to profile file imported at the top of this file to match template oids with their "subprofile" name -->
    <xsl:template match="cda:templateId" mode="template2subprofile">
        <xsl:variable name="vTemplateURI" select="lcg:fcnGetTemplateURI(.)" />
        <xsl:for-each select="$template-subprofile-mapping/map[@templateURI = $vTemplateURI]">
            <xsl:value-of select="@subprofileName" />
        </xsl:for-each>
    </xsl:template>

    <!-- TEMPLATE: Add meta to participant elements that are profiles in FHIR but not separate templates in CDA -->
    <xsl:template name="add-participant-meta">
        <xsl:variable name="profiles">
            <xsl:apply-templates select="self::node()" mode="participant2profile" />
        </xsl:variable>
        <xsl:if test="$profiles/fhir:profile">
            <!-- 20261124 Claude (RT-B2): same de-duplication as add-meta (a row listed twice in
                 participant-profile-mapping.xml gave the same profile twice). -->
            <meta>
                <xsl:for-each select="$profiles/node()">
                    <xsl:if test="not(self::fhir:profile[@value = preceding-sibling::fhir:profile/@value])">
                        <xsl:copy-of select="." />
                    </xsl:if>
                </xsl:for-each>
            </meta>
        </xsl:if>
    </xsl:template>

    <!-- TEMPLATE: Match the particpants with their profiles to add meta -->
    <xsl:template match="*" mode="participant2profile">
        <!-- Get the current node because we lose context when we iterate through the ClinicalDocument/templateIds -->
        <xsl:variable name="vContext" as="node()" select="." />
        <!-- Could be multiple ClinicalDocument templateIds we need to check -->
        <xsl:for-each select="/cda:ClinicalDocument/cda:templateId">
            <!-- Get our string with templateId for the beginning of the XPath -->
            <xsl:variable name="vClinicalDocument">
                <xsl:choose>
                    <xsl:when test="@extension">
                        <xsl:value-of select="concat('ClinicalDocument[templateId/@root=''', @root, '''][templateId/@extension=''', @extension, ''']/')" />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="concat('ClinicalDocument[templateId/@root=''', @root, ''']/')" />
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:variable>
            <!-- Get the full XPath for this node -->
            <xsl:variable name="vParticipantXPath">
                <xsl:value-of select="concat($vClinicalDocument, lcg:fcnGetXPath($vContext, name($vContext)))" />
            </xsl:variable>
            <!-- Check to see if it exists in our mapping file and if it does get the profile it maps to -->
            <xsl:for-each select="$participant-profile-mapping/map[@participantXPath = $vParticipantXPath]">
                <profile value="{@profileURI}" />
                <xsl:comment>CDA participant: <xsl:value-of select="$vParticipantXPath" /></xsl:comment>
            </xsl:for-each>
        </xsl:for-each>
    </xsl:template>

    <!-- FUNCTION: to return templateId with root and extension and prefix -->
    <xsl:function name="lcg:fcnGetTemplateURI" as="xs:string">
        <xsl:param name="pTemplateId" />
        <xsl:variable name="vTemplateURI">
            <xsl:text>urn:hl7ii:</xsl:text>
            <xsl:value-of select="$pTemplateId/@root" />
            <xsl:if test="$pTemplateId/@extension">
                <xsl:text>:</xsl:text>
                <xsl:value-of select="$pTemplateId/@extension" />
            </xsl:if>
        </xsl:variable>
        <xsl:value-of select="$vTemplateURI" />
    </xsl:function>

    <!-- FUNCTION:  to return XPath of the element -->
    <xsl:function name="lcg:fcnGetXPath" as="xs:string">
        <xsl:param name="pNode" as="node()" />
        <xsl:param name="pXPathStr" as="xs:string" />
        <xsl:choose>
            <!-- Go up the tree to ClinicalDocument and exit with everything up to there -->
            <xsl:when test="name($pNode/parent::*) = 'ClinicalDocument'">
                <xsl:value-of select="$pXPathStr" />
            </xsl:when>
            <!-- Otherwise build up XPath reversing up the tree -->
            <xsl:otherwise>
                <xsl:value-of select="lcg:fcnGetXPath($pNode/parent::*, concat(name($pNode/parent::*), '/', $pXPathStr))" />
            </xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <!-- TEMPLATE: Convert OIDs to their uri equivalents - these are stored in mapping file oid-uri-mapping-r4.xml -->
    <xsl:template name="convertOID">
        <xsl:param name="oid" />

        <!--<xsl:choose>
            <xsl:when test="$oid-uri-mapping/map[@oid = $oid]">
                <xsl:value-of select="$oid-uri-mapping/map[@oid = $oid][1]/@uri" />
            </xsl:when>
            <xsl:otherwise>
                <xsl:choose>
                    <xsl:when test="contains($oid, '.')">urn:oid:</xsl:when>
                    <xsl:when test="contains($oid, '-')">urn:uuid:</xsl:when>
                </xsl:choose>
                <xsl:value-of select="$oid" />
            </xsl:otherwise>
        </xsl:choose>-->
        <xsl:choose>
            <xsl:when test="key('oid-uri-mapping-key', $oid)">
                <xsl:value-of select="key('oid-uri-mapping-key', $oid)[1]/@uri" />
            </xsl:when>
            <xsl:otherwise>
                <xsl:choose>
                    <xsl:when test="contains($oid, '.')">urn:oid:</xsl:when>
                    <xsl:when test="contains($oid, '-')">urn:uuid:</xsl:when>
                </xsl:choose>
                <xsl:value-of select="$oid" />
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template name="get-reference-text">
        <xsl:param name="pTextElement" />

        <xsl:choose>
            <xsl:when test="$pTextElement/cda:reference">
                <xsl:variable name="vTextReference">
                    <xsl:value-of select="substring($pTextElement/cda:reference/@value, 2)" />
                </xsl:variable>
                <!-- 20261211 Claude (SG decision 2026-12-11, option 1): the referenced narrative is carried as plain
                     text: every piece of text inside the referenced element, in document order, joined by single
                     spaces, so table cells and line breaks become spaces. An element with no text of its own (a
                     table row, a paragraph holding only content elements) used to be written out as escaped markup,
                     and an element with both text and child elements lost the text inside the children. C-CDA on
                     FHIR mapping guidance: resolve the reference, remove the markup, store plain text. Markup inside
                     a word (for example sub or sup) also gets a space. A no-break space counts as a space, so a cell
                     holding only one adds nothing. -->
                <xsl:value-of select="normalize-space(translate(string-join(key('text-reference-key', $vTextReference)//text(), ' '), '&#160;', ' '))" />
            </xsl:when>
            <xsl:when test="$pTextElement">
                <xsl:value-of select="$pTextElement" />
            </xsl:when>
        </xsl:choose>
    </xsl:template>

    <!-- 20261124 Claude (re-trace finding RT-B4): removed the named template resource-reference. Its only
         caller was the Pregnancy Outcome template, which now references its parent observation directly;
         the template searched the whole document by templateId root and joined every match into one
         reference value. -->

    <!-- MD: Add encompassingEncounter reference -->
    <xsl:template name="encompassingEncounter-reference">
        <xsl:param name="pElementName">encounter</xsl:param>
        <!-- TODO: handle multiple subjects (record as a group where allowed - needed for HAI) -->
        <!-- 20260729 Claude: Fix - the reference was emitted unconditionally, so a document with no
             componentOf/encompassingEncounter produced an empty reference (urn:uuid:); now omitted when absent -->
        <xsl:if test="/cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter">
            <xsl:element name="{$pElementName}">
                <reference value="urn:uuid:{/cda:ClinicalDocument/
                    cda:componentOf/cda:encompassingEncounter[1]/@lcg:uuid}" />
            </xsl:element>
        </xsl:if>
    </xsl:template>

    <xsl:template name="subject-reference">
        <xsl:param name="pElementName">subject</xsl:param>
        <xsl:element name="{$pElementName}">
            <xsl:choose>
                <xsl:when test="cda:subject">
                    <reference value="urn:uuid:{cda:subject/@lcg:uuid}" />
                </xsl:when>
                <xsl:when test="ancestor::cda:section[1]/cda:subject">
                    <reference value="urn:uuid:{ancestor::cda:section[1]/cda:subject/@lcg:uuid}" />
                </xsl:when>
                <xsl:otherwise>
                    <reference value="urn:uuid:{/cda:ClinicalDocument/cda:recordTarget[1]/@lcg:uuid}" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <xsl:template name="author-reference">
        <xsl:param name="pElementName">author</xsl:param>
        <!-- If the resource can take PractitionerRole this will be true, otherwise false -->
        <xsl:param name="pPractitionerRole" as="xs:boolean" select="true()" />
        <!-- TODO: handle multiple authors. May not be legal for all resources.  -->
        <!-- TODO: some resources can't take PractitionerRole, so handle just a Practitioner.   -->
        <!-- SG: Updated to handle no author (default to encompassingEncounter/responsibleParty/assignedEntity and
         if there isn't one of those either, don't create element
         Updating for resources that can't take PractitionerRole (testing for pPractitionerRole) -->
        <xsl:choose>
            <!-- direct performer/author - either contained in the template or in the containing act or organizer -->
            <xsl:when test="
                    $pPractitionerRole = true() and (cda:performer or
                    cda:author or
                    ancestor::cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3']]/cda:performer or
                    ancestor::cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3']]/cda:author or
                    ancestor::cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1']]/cda:performer or
                    ancestor::cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1']]/cda:author)">
                <xsl:for-each select="cda:performer">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedEntity/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="cda:author">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthor/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="ancestor::cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3']]/cda:performer">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedEntity/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="ancestor::cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3']]/cda:author">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthor/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="ancestor::cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1']]/cda:performer">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedEntity/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="ancestor::cda:organizer[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.1']]/cda:author">
                    <xsl:apply-templates select="." mode="rename-reference-participant">
                        <xsl:with-param name="pElementName" select="$pElementName" />
                    </xsl:apply-templates>
                    <!--<xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthor/@lcg:uuid}" />
                    </xsl:element>-->
                </xsl:for-each>
            </xsl:when>
            <!-- when there is nothing above, start looking further afield - check the containing section/author -->
            <xsl:when test="$pPractitionerRole = true() and ancestor::cda:section/cda:author">
                <xsl:for-each select="ancestor::cda:section/cda:author">
                    <xsl:apply-templates select="." mode="rename-reference-participant">
                        <xsl:with-param name="pElementName" select="$pElementName" />
                    </xsl:apply-templates>
                    <!--<xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthor/@lcg:uuid}" />
                    </xsl:element>-->
                </xsl:for-each>
            </xsl:when>
            <!-- when there is no section author - look at the ClinicalDocument/author -->
            <xsl:when test="$pPractitionerRole = true() and /cda:ClinicalDocument/cda:author">
                <xsl:for-each select="/cda:ClinicalDocument/cda:author">
                    <xsl:apply-templates select="." mode="rename-reference-participant">
                        <xsl:with-param name="pElementName" select="$pElementName" />
                    </xsl:apply-templates>
                    <!--<xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthor/@lcg:uuid}" />
                    </xsl:element>-->
                </xsl:for-each>
            </xsl:when>
            <!-- when there is none of the above authors - look at the encompassingEncounter/responsibleParty -->
            <xsl:when test="$pPractitionerRole = true() and /cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter/cda:responsibleParty/cda:assignedEntity">
                <xsl:for-each select="/cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter/cda:responsibleParty[cda:assignedEntity]">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedEntity/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
            </xsl:when>
            <!-- when PractitionerRole isn't allowed -->
            <xsl:when
                test="$pPractitionerRole = false() and (/cda:ClinicalDocument/cda:author/cda:assignedAuthor/cda:assignedPerson or /cda:ClinicalDocument/cda:author/cda:assignedAuthor/cda:assignedAuthoringDevice)">
                <xsl:for-each select="/cda:ClinicalDocument/cda:author/cda:assignedAuthor[cda:assignedPerson]">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedPerson/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="/cda:ClinicalDocument/cda:author/cda:assignedAuthor[cda:assignedAuthoringDevice]">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthoringDevice/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
            </xsl:when>
            <xsl:when
                test="$pPractitionerRole = false() and (/cda:ClinicalDocument/cda:author/cda:assignedAuthor/cda:assignedPerson or /cda:ClinicalDocument/cda:author/cda:assignedAuthor/cda:assignedAuthoringDevice)">
                <xsl:for-each select="/cda:ClinicalDocument/cda:author/cda:assignedAuthor[cda:assignedPerson]">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedPerson/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
                <xsl:for-each select="/cda:ClinicalDocument/cda:author/cda:assignedAuthor[cda:assignedAuthoringDevice]">
                    <xsl:element name="{$pElementName}">
                        <reference value="urn:uuid:{cda:assignedAuthoringDevice/@lcg:uuid}" />
                    </xsl:element>
                </xsl:for-each>
            </xsl:when>

            <xsl:otherwise>
                <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                    <valueCode value="unknown" />
                </extension>
                <xsl:comment>WARNING: No author reference found</xsl:comment>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.80']]" mode="reference">
        <xsl:param name="wrapping-elements" />
        <!-- Remove Encounter Diagnosis wrappers, since maps to Condition.category -->
        <!-- 20260803 Claude (item 41): skip suppressed templates when unwrapping - they produce no
             resource, so a reference to them dangles (same rule as section entries and item 40). -->
        <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])]">
            <xsl:apply-templates select="." mode="reference">
                <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
            </xsl:apply-templates>
        </xsl:for-each>
    </xsl:template>

    <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.80']]" mode="bundle-entry">
        <!-- Remove Encounter Diagnosis wrappers, since maps to Condition.category -->
        <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)]">
            <xsl:apply-templates select="." mode="bundle-entry" />
        </xsl:for-each>
    </xsl:template>
  
  
  <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.36']]" mode="reference">
    <xsl:param name="wrapping-elements" />
    <!-- Remove Admission Medication wrappers, since maps to MedicationAdministration -->
    <!-- 20260803 Claude (item 41): skip suppressed templates when unwrapping - they produce no
         resource, so a reference to them dangles (same rule as section entries and item 40). -->
    <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)][not(cda:templateId[key('templates-to-suppress-key', @root)])]">
      <xsl:apply-templates select="." mode="reference">
        <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
      </xsl:apply-templates>
    </xsl:for-each>
  </xsl:template>
  
  <xsl:template match="cda:act[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.36']]" mode="bundle-entry">
    <!-- Remove Admission Medication wrappers, since maps to MedicationAdministration -->
    <xsl:for-each select="cda:entryRelationship/cda:*[not(@nullFlavor)]">
      <xsl:apply-templates select="." mode="bundle-entry" />
    </xsl:for-each>
  </xsl:template>

    <xsl:template match="cda:*[@nullFlavor]" mode="bundle-entry">
        <!-- Suppress -->
    </xsl:template>

    <!-- TEMPLATE: Uses the lab-status-mapping file imported at the top of this file to match cda lab status with fhir equivalents -->
    <xsl:template match="cda:value" mode="map-lab-status">
        <xsl:param name="pElementName" select="'status'" />
        <xsl:variable name="vLabStatus" select="@code" />
        <xsl:element name="{$pElementName}">
            <xsl:choose>
                <xsl:when test="$lab-status-mapping/map[@cdaLabStatus = $vLabStatus]">
                    <xsl:attribute name="value" select="$lab-status-mapping/map[@cdaLabStatus = $vLabStatus]/@fhirLabStatus" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:attribute name="value" select="'final'" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Uses the result-status-mapping file imported at the top of this file to match cda result status with fhir equivalents -->
    <xsl:template match="cda:statusCode" mode="map-result-status">
        <xsl:param name="pElementName" select="'status'" />
        <xsl:variable name="vResultStatus" select="@code" />
        <xsl:element name="{$pElementName}">
            <xsl:choose>
                <xsl:when test="$result-status-mapping/map[@cdaResultStatus = $vResultStatus]">
                    <xsl:attribute name="value" select="$result-status-mapping/map[@cdaResultStatus = $vResultStatus]/@fhirLabStatus" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:attribute name="value" select="'final'" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Uses the medication-status-mapping file imported at the top of this file to match cda medication status with fhir equivalents -->
    <xsl:template match="cda:statusCode" mode="map-medication-status">
        <xsl:param name="pMoodCode" />
        <xsl:param name="pMedicationResource" />

        <xsl:variable name="vMedicationStatus" select="@code" />
        <xsl:element name="status">
            <xsl:choose>
                <xsl:when test="$medication-status-mapping/map[@cdaMedicationStatus = $vMedicationStatus and @cdaMedicationMoodCode = $pMoodCode and @fhirMedicationResource = $pMedicationResource]">
                    <xsl:attribute name="value"
                        select="$medication-status-mapping/map[@cdaMedicationStatus = $vMedicationStatus and @cdaMedicationMoodCode = $pMoodCode and @fhirMedicationResource = $pMedicationResource]/@fhirMedicationStatus"
                     />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:choose>
                        <xsl:when test="$pMoodCode = 'EVN'">
                            <xsl:attribute name="value" select="'completed'" />
                        </xsl:when>
                        <xsl:otherwise>
                            <xsl:attribute name="value" select="'active'" />
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Uses the immunization-status-mapping file imported at the top of this file to match cda immunization status with fhir equivalents -->
    <xsl:template match="cda:statusCode" mode="map-immunization-status">
        <xsl:variable name="vImmunizationStatus" select="@code" />
        <xsl:element name="status">
            <xsl:choose>
                <xsl:when test="$immunization-status-mapping/map[@cdaImmunizationStatus = $vImmunizationStatus]">
                    <xsl:attribute name="value" select="$immunization-status-mapping/map[@cdaImmunizationStatus = $vImmunizationStatus]/@fhirImmunizationStatus" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:attribute name="value" select="'completed'" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Uses the specimen-status-mapping file imported at the top of this file to match cda specimen status with fhir equivalents -->
    <xsl:template match="cda:statusCode" mode="map-specimen-status">
        <xsl:variable name="vSpecimenStatus" select="@code" />
        <xsl:element name="status">
            <xsl:choose>
                <xsl:when test="$specimen-status-mapping/map[@cdaSpecimenStatus = $vSpecimenStatus]">
                    <xsl:attribute name="value" select="$specimen-status-mapping/map[@cdaSpecimenStatus = $vSpecimenStatus]/@fhirSpecimenStatus" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:attribute name="value" select="'available'" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Map Lab Result Status values to Observation.status values -->
    <!--<xsl:template match="cda:value" mode="map-lab-status">
    <xsl:choose>
      <!-\- Order received; specimen not yet received -\->
      <xsl:when test="@code = 'O'">
        <status value="registered" />
      </xsl:when>
      <!-\- No results available; specimen received procedure incomplete -\->
      <xsl:when test="@code = 'I'">
        <status value="registered" />
      </xsl:when>
      <!-\- No results available; procedure scheduled, but not done -\->
      <xsl:when test="@code = 'S'">
        <status value="registered" />
      </xsl:when>
      <!-\- Some, but not all, results available -\->
      <xsl:when test="@code = 'A'">
        <status value="preliminary" />
      </xsl:when>
      <!-\- Preliminary: A verified early result is available, final results not yet obtained -\->
      <xsl:when test="@code = 'P'">
        <status value="preliminary" />
      </xsl:when>
      <!-\- Correction to results (Corrected result and order is final) -\->
      <xsl:when test="@code = 'C'">
        <status value="final" />
      </xsl:when>
      <!-\- Results stored; not yet verified -\->
      <xsl:when test="@code = 'R'">
        <status value="preliminary" />
      </xsl:when>
      <!-\- Final results; results stored and verified. Can only be changed with a corrected result. -\->
      <xsl:when test="@code = 'F'">
        <status value="final" />
      </xsl:when>
      <!-\- No results available; Order canceled. -\->
      <xsl:when test="@code = 'X'">
        <status value="cancelled" />
      </xsl:when>
      <!-\- Corrected result but order is not final -\->
      <xsl:when test="@code = 'M'">
        <status value="corrected" />
      </xsl:when>
      <xsl:otherwise>
        <status value="final" />
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
-->

    <!-- TEMPLATE: Uses the lab-obs-status-mapping file imported at the top of this file to match cda lab obs status with fhir equivalents -->
    <xsl:template match="cda:value" mode="map-lab-obs-status">
        <xsl:param name="pElementName" select="'status'" />
        <xsl:variable name="vStatus" select="@code" />
        <xsl:element name="{$pElementName}">
            <xsl:choose>
                <xsl:when test="$lab-obs-status-mapping/map[@cdaLabObsStatus = $vStatus]">
                    <xsl:attribute name="value" select="$lab-obs-status-mapping/map[@cdaLabObsStatus = $vStatus]/@fhirLabObsStatus" />
                </xsl:when>
                <xsl:otherwise>
                    <xsl:attribute name="value" select="'final'" />
                </xsl:otherwise>
            </xsl:choose>
        </xsl:element>
    </xsl:template>

    <!-- TEMPLATE: Map Lab Result Observation Status values to Observation.status values -->
    <!--<xsl:template match="cda:value" mode="map-lab-obs-status">
    <xsl:choose>
      <!-\- Amended based on adjustments provided by the Placer (Physician) regarding patient demographics (such as age and/or gender or other patient specific information -\->
      <xsl:when test="@code = 'A'">
        <status value="amended" />
      </xsl:when>
      <!-\- Appended Report - Final results reviewed and further information provided for clarity without change to the original result values. -\->
      <xsl:when test="@code = 'B'">
        <status value="final" />
      </xsl:when>
      <!-\-Record coming over is a correction and thus replaces a final result -\->
      <xsl:when test="@code = 'C'">
        <status value="final" />
      </xsl:when>
      <!-\- Final results -\->
      <xsl:when test="@code = 'F'">
        <status value="final" />
      </xsl:when>
      <!-\- Specimen in lab; results pending -\->
      <xsl:when test="@code = 'I'">
        <status value="registered" />
      </xsl:when>
      <!-\- Order detail description only (no result) -\->
      <xsl:when test="@code = 'O'">
        <status value="registered" />
      </xsl:when>
      <!-\- Preliminary results -\->
      <xsl:when test="@code = 'P'">
        <status value="preliminary" />
      </xsl:when>
      <!-\- Results entered - not verified -\->
      <xsl:when test="@code = 'R'">
        <status value="preliminary" />
      </xsl:when>
      <!-\- Results status change to final without retransmitting results already sent as 'preliminary.'  E.g., radiology changes status from preliminary to final -\->
      <xsl:when test="@code = 'U'">
        <status value="final" />
      </xsl:when>
      <!-\- Verified - Final results reviewed and confirmed to be correct, no change to result value, normal range or abnormal flag -\->
      <xsl:when test="@code = 'V'">
        <status value="final" />
      </xsl:when>
      <!-\- Post original as wrong, e.g., transmitted for wrong patient -\->
      <xsl:when test="@code = 'W'">
        <status value="entered-in-error" />
      </xsl:when>
      <!-\- Results cannot be obtained for this observation -\->
      <xsl:when test="@code = 'X'">
        <status value="cancelled" />
      </xsl:when>
      <xsl:otherwise>
        <status value="final" />
      </xsl:otherwise>
    </xsl:choose>
  </xsl:template>
-->
    <!-- FUNCTION: Map nullFlavor values -->

    <!-- 20261203 Claude (SG decision 2026-12-03): readable name of a nullFlavor, used for the text of the US Core
         race and ethnicity extensions. Names completed (No information, Temporarily unavailable, ...); a value
         that is not a nullFlavor gives "Unknown". -->
    <xsl:function name="lcg:fcnMapNullFlavor" as="xs:string">
        <xsl:param name="pNullFlavorValue" as="xs:string" />
        <xsl:choose>
            <xsl:when test="$pNullFlavorValue = 'ASKU'">Asked but unknown</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'MSK'">Masked</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'NINF'">Negative infinity</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'NI'">No information</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'NA'">Not applicable</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'NASK'">Not asked</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'OTH'">Other</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'PINF'">Positive infinity</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'QS'">Sufficient quantity</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'NAV'">Temporarily unavailable</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'TRC'">Trace</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'UNC'">Un-encoded</xsl:when>
            <xsl:when test="$pNullFlavorValue = 'UNK'">Unknown</xsl:when>
            <xsl:otherwise>Unknown</xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <!-- Returns full data absent reason extension -->
    <xsl:template match="@nullFlavor" mode="data-absent-reason-extension">
        <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
            <xsl:element name="valueCode">
                <xsl:attribute name="value">
                    <xsl:choose>
                        <xsl:when test=". = 'UNK'">unknown</xsl:when>
                        <xsl:when test=". = 'NA'">not-applicable</xsl:when>
                        <xsl:when test=". = 'MSK'">masked</xsl:when>
                        <xsl:when test=". = 'NINF'">negative-infinity</xsl:when>
                        <xsl:when test=". = 'PINF'">positive-infinity</xsl:when>
                        <xsl:when test=". = 'ASKU'">asked-unknown</xsl:when>
                        <xsl:when test=". = 'NAV'">temp-unknown</xsl:when>
                        <xsl:when test=". = 'NASK'">not-asked</xsl:when>
                        <xsl:when test=". = 'NI'">unknown</xsl:when>
                        <xsl:otherwise>unknown</xsl:otherwise>
                    </xsl:choose>
                </xsl:attribute>
            </xsl:element>
        </extension>
    </xsl:template>

    <!-- This is for Observation.dataAbsentReason only  -->
    <!-- 20260902 Claude (register B18a, seen live x2 in eICRTN2Scrubbed - employment + pregnancy
         status): the coding's system was the VALUE SET url (http://hl7.org/fhir/ValueSet/...),
         which the validator rejects with "The Coding references a value set, not a code system".
         The codes themselves (unknown, masked, ...) live in the terminology.hl7.org CodeSystem,
         which is what Observation.dataAbsentReason's required binding expects. Single shared site;
         all seven callers are Observation.xslt value/@nullFlavor branches. Zero reachability in the
         pre-TN2 corpus (grepped every layer-2/3b output). -->
    <xsl:template match="@nullFlavor" mode="data-absent-reason">
        <dataAbsentReason>
            <coding>
                <system value="http://terminology.hl7.org/CodeSystem/data-absent-reason" />
                <xsl:element name="code">
                    <xsl:attribute name="value">
                        <xsl:choose>
                            <xsl:when test=". = 'UNK'">unknown</xsl:when>
                            <xsl:when test=". = 'NA'">not-applicable</xsl:when>
                            <xsl:when test=". = 'MSK'">masked</xsl:when>
                            <xsl:when test=". = 'NINF'">negative-infinity</xsl:when>
                            <xsl:when test=". = 'PINF'">positive-infinity</xsl:when>
                            <xsl:when test=". = 'ASKU'">asked-unknown</xsl:when>
                            <xsl:when test=". = 'NAV'">temp-unknown</xsl:when>
                            <xsl:when test=". = 'NASK'">not-asked</xsl:when>
                            <xsl:when test=". = 'NI'">unknown</xsl:when>
                            <xsl:otherwise>unknown</xsl:otherwise>
                        </xsl:choose>
                    </xsl:attribute>
                </xsl:element>
            </coding>
        </dataAbsentReason>
    </xsl:template>

    <!-- FUNCTION: classify what KIND of resource a participation's reference will land on.
         20260824 Claude (per SG). Returns one of:
           'person'     - carries an assignedPerson (a PractitionerRole exists at the role element's uuid)
           'device'     - carries an assignedAuthoringDevice, or is hollow and routed to one
           'org-direct' - person-less with a representedOrganization directly on the role element
           'org-routed' - HOLLOW (ids only) and update-referenced-actor-uuids rewrote its uuid onto an
                          organization element elsewhere in the document (*Organization* by local-name)
           'patient'    - HOLLOW and routed onto the recordTarget (route-matched-participation-uuid
                          redirects a patientRole match to its recordTarget parent, where the Patient
                          resource lives) - 20260825 Claude (B15): needed by Encounter.participant,
                          whose individual cannot reference Patient; person-only sites
                          (Procedure.recorder, Condition/Procedure.asserter) still EMIT for this kind,
                          because Patient is a legal target there (the rename template below has no
                          'patient' branch, so it falls through to the plain role-uuid reference)
           'other'      - everything else, including an unmatched hollow participation (lcg:unmatched,
                          item 41 - its target is the identifier-only Practitioner)
         Accepts any participation wrapping an assignedAuthor or assignedEntity: author, performer,
         informant (20260825, B15a - Procedure.asserter), responsibleParty, encounterParticipant
         (20260825, B15b - Encounter.participant; note only hollow assignedAuthor is ever REWRITTEN by
         update-referenced-actor-uuids, so routed kinds can only arise on author participations).
         Used by the rename-reference-participant template below and by the companion
         org-practitionerrole-entry template in cda2fhir-PractitionerRole.xslt, so the reference side
         and the creation side can never disagree about a participation's kind. -->
    <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-B19): blood pressure pairing.
         A us-core-blood-pressure Observation is built from the systolic Vital Sign Observation (8480-6)
         and needs its diastolic (8462-4). C-CDA sets no order for organizer components, so they are
         paired by order within the organizer: first systolic with first diastolic, second with second.
         (The diastolic used to be taken only from the component directly after the systolic, and one
         anywhere else was dropped.) Both functions look only at Vital Sign Observations (22.4.27) that
         are components of the same organizer. -->
    <xsl:function name="lcg:bp-components" as="element()*">
        <xsl:param name="pObservation" as="element()" />
        <xsl:param name="pCode" as="xs:string" />
        <xsl:sequence
            select="$pObservation/parent::cda:component/parent::cda:organizer/cda:component/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.27']][cda:code[@code = $pCode]]" />
    </xsl:function>
    <!-- the diastolic observation that belongs to this systolic one, if any -->
    <xsl:function name="lcg:bp-paired-diastolic" as="element()?">
        <xsl:param name="pSystolic" as="element()" />
        <xsl:variable name="vPosition" select="count(lcg:bp-components($pSystolic, '8480-6')[. &lt;&lt; $pSystolic]) + 1" />
        <xsl:sequence select="lcg:bp-components($pSystolic, '8462-4')[$vPosition]" />
    </xsl:function>
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A12): section authors.
         lcg:section-is-omitted holds the rules that decide whether a CDA section is left out of the
         Composition (moved here unchanged from the cda:section template in cda2fhir-Composition.xslt, so the
         Composition and the section-author Provenance cannot disagree).
         lcg:section-authors is the authors of a section that carry something usable.
         lcg:section-element-id is the Element.id given to a Composition.section that has such an author; it
         is what the author's Provenance.target names in the targetElement extension. Position based, so it
         is the same on every run. -->
    <xsl:function name="lcg:section-is-omitted" as="xs:boolean">
        <xsl:param name="pSection" as="element()" />
        <xsl:variable name="vSectionText" select="string($pSection/cda:text)" />
        <xsl:variable name="vRoots" select="$pSection/cda:templateId/@root" />
        <xsl:sequence
            select="
                (: eICR: the encounters section is not carried as a section, the encounter goes in Composition.encounter :)
                ($gvCurrentIg = 'eICR' and $vRoots = '2.16.840.1.113883.10.20.22.2.22.1')
                (: eICR: a section with nullFlavor NI, no entry and no text, unless it is one of the required sections :)
                or ($gvCurrentIg = 'eICR' and $pSection/@nullFlavor = 'NI' and not($pSection/cda:entry) and not($vSectionText)
                    and not($vRoots = ('2.16.840.1.113883.10.20.22.2.12', '1.3.6.1.4.1.19376.1.5.3.1.1.13.2.1', '1.3.6.1.4.1.19376.1.5.3.1.3.4', '2.16.840.1.113883.10.20.22.2.5.1', '2.16.840.1.113883.10.20.22.2.3.1', '2.16.840.1.113883.10.20.22.2.38', '2.16.840.1.113883.10.20.22.2.17')))
                (: eICR: a section that must have an entry, with nullFlavor NI and no entry :)
                or ($gvCurrentIg = 'eICR' and $pSection/@nullFlavor = 'NI' and not($pSection/cda:entry)
                    and $vRoots = ('2.16.840.1.113883.10.20.22.2.10', '2.16.840.1.113883.10.20.22.2.2.1', '2.16.840.1.113883.10.20.22.2.7.1'))" />
    </xsl:function>
    <xsl:function name="lcg:section-authors" as="element()*">
        <xsl:param name="pSection" as="element()" />
        <xsl:sequence select="$pSection/cda:author[cda:*[cda:*[not(@nullFlavor)]]]" />
    </xsl:function>
    <xsl:function name="lcg:section-element-id" as="xs:string">
        <xsl:param name="pSection" as="element()" />
        <xsl:sequence select="concat('section-', count($pSection/preceding::cda:section) + count($pSection/ancestor::cda:section) + 1)" />
    </xsl:function>
    <!-- true for a diastolic organizer component that has no systolic to go with: it is then emitted as
         a vital-sign Observation of its own instead of being folded into a blood pressure Observation -->
    <xsl:function name="lcg:bp-diastolic-is-unpaired" as="xs:boolean">
        <xsl:param name="pObservation" as="element()" />
        <xsl:sequence
            select="exists($pObservation[self::cda:observation][cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.27']][cda:code[@code = '8462-4']][parent::cda:component/parent::cda:organizer])
                    and count(lcg:bp-components($pObservation, '8462-4')[. &lt;&lt; $pObservation]) ge count(lcg:bp-components($pObservation, '8480-6'))" />
    </xsl:function>

    <!-- 20261211 Claude (SG decision 2026-12-11, option 2): true for a participation that identifies nobody:
         its assignedAuthor or assignedEntity has no person, device or organization and no id that is not
         null-flavored (for example <id nullFlavor="UNK"/> with a null-flavored addr and telecom). No resource
         can be built for it, so nothing may reference it: rename-reference-participant writes no reference
         and no Provenance is created (cda2fhir-Provenance.xslt). Its time is still read where a resource
         has an element for it (Condition.recordedDate, ServiceRequest.authoredOn, Observation.issued). -->
    <xsl:function name="lcg:participation-is-empty" as="xs:boolean">
        <xsl:param name="pParticipation" as="element()" />
        <xsl:variable name="vRole" select="($pParticipation/cda:assignedAuthor | $pParticipation/cda:assignedEntity)[1]" />
        <xsl:sequence
            select="exists($vRole) and not($vRole/cda:assignedPerson) and not($vRole/cda:assignedAuthoringDevice) and not($vRole/cda:representedOrganization) and not($vRole/cda:id[not(@nullFlavor)])" />
    </xsl:function>

    <xsl:function name="lcg:participation-target-kind" as="xs:string">
        <xsl:param name="pParticipation" as="element()" />
        <xsl:choose>
            <xsl:when test="$pParticipation/cda:*/cda:assignedPerson">person</xsl:when>
            <xsl:when test="$pParticipation/cda:*/cda:assignedAuthoringDevice">device</xsl:when>
            <xsl:when test="$pParticipation/cda:*/cda:representedOrganization">org-direct</xsl:when>
            <xsl:when test="$pParticipation/cda:assignedAuthor or $pParticipation/cda:assignedEntity">
                <xsl:variable name="vTargetUuid" select="($pParticipation/cda:assignedAuthor | $pParticipation/cda:assignedEntity)[1]/@lcg:uuid" />
                <xsl:variable name="vTargets" select="root($pParticipation)//cda:*[@lcg:uuid = $vTargetUuid]" />
                <xsl:choose>
                    <xsl:when test="$vTargets[contains(local-name(), 'Organization')]">org-routed</xsl:when>
                    <xsl:when test="$vTargets[self::cda:assignedAuthoringDevice]">device</xsl:when>
                    <!-- 20260825 Claude (B15): routed onto the recordTarget - the Patient resource -->
                    <xsl:when test="$vTargets[self::cda:recordTarget]">patient</xsl:when>
                    <xsl:otherwise>other</xsl:otherwise>
                </xsl:choose>
            </xsl:when>
            <xsl:otherwise>other</xsl:otherwise>
        </xsl:choose>
    </xsl:function>

    <!-- TEMPLATE: Returns a referenced participant
         Need to figure out what is contained the participant so the reference can be returned at the correct level
         20260824 Claude (per SG): pPersonOnlyTargets - pass true() from call sites whose FHIR element
         restricts reference targets to Practitioner|PractitionerRole|Patient|RelatedPerson
         (e.g. Procedure.recorder, Condition.asserter). A person-less participation - one carrying a
         representedOrganization directly, or a HOLLOW one (ids only) whose uuid the
         update-referenced-actor-uuids phase routed to an organization - would otherwise emit a
         reference to an Organization, which the validator rejects ("Invalid Resource target type.
         Found Organization..."; live in the TN eICR: four procedures authored by ids that resolve
         to a person-less org author). Per SG's decision (2026-08-24, replacing an interim omission
         design): the organization authorship is PRESERVED by referencing a companion org-only
         PractitionerRole instead - base-valid (practitioner and organization are both 0..1 in R4).
         It claims no meta.profile, because us-core-practitionerrole 3.1.1 requires practitioner
         1..1; the eicr profiles' recorder/asserter targetProfiles are the BASE resource types, and
         the eicr-document-bundle entry slicing is open - same precedent as the 4.40 planned
         Encounter. Probe-validated 2026-08-24 on the TN eICR: 4 target-type errors GONE, zero new
         issues at any severity. The companion resource is created by the org-practitionerrole-entry
         mode (cda2fhir-PractitionerRole.xslt), applied by the SAME resource's bundle-entry template
         so emit-reference/create-resource stay in step. Its uuid:
           org-direct -> the role element's own uuid (free: for person-less participations the
                         participant-priority creates only the Organization there)
           org-routed -> the role element's uuid IS the organization's after rewriting, and the
                         parent participation's uuid may carry a Provenance - so the companion lives
                         at the uuid of the role's FIRST cda:id (every element is stamped in phase 1,
                         and a routed participation always has ids - that is what it was matched by)
         A DEVICE (direct or routed) cannot be wrapped this way (PractitionerRole.practitioner
         cannot reference Device) and is OMITTED - these elements are 0..1. 'person' and 'other'
         (incl. unmatched, item 41) emit exactly as before.
         20260825 Claude (B15):
         - match extended with cda:informant (Procedure.asserter applies informant[1] here; it used
           to fall through to XSLT built-in rules, which copied the informant's TEXT into the
           Procedure), and with cda:responsibleParty | cda:encounterParticipant so the
           Encounter.participant loop can classify/wrap through this same template.
         - pOmitDeviceTargets: opt-in for call sites whose FHIR element allows Organization but NOT
           Device (Observation.performer: Practitioner|PractitionerRole|Organization|CareTeam|
           Patient|RelatedPerson in R4 base, us-core-observation-lab 3.1.1 and the us-ph observation
           profiles 2.1.2 alike). It suppresses ONLY the device-target emission - the direct
           assignedAuthoringDevice branch and a hollow participation routed to a device - leaving
           person/org/patient/other behavior exactly as before (the org-wrap branches below stay
           gated on pPersonOnlyTargets). Do NOT pass it for MedicationRequest.performer or
           ServiceRequest.performer - their R4/us-core target lists include Device.
         - 'patient' kind (hollow author routed to the recordTarget) deliberately has NO branch
           here: it falls through to the plain role-uuid reference, so person-only sites
           (Procedure.recorder / asserter, Condition.asserter) still emit a Patient reference -
           Patient is in their target lists. Sites that cannot take Patient (Encounter.participant)
           suppress the whole wrapper at the call site before applying this template. -->
    <xsl:template match="cda:author | cda:performer | cda:informant | cda:responsibleParty | cda:encounterParticipant" mode="rename-reference-participant">
        <xsl:param name="pElementName" />
        <xsl:param name="pParticipantType" />
        <xsl:param name="pPersonOnlyTargets" select="false()" />
        <xsl:param name="pOmitDeviceTargets" select="false()" />
        <xsl:variable name="vKind" select="if ($pPersonOnlyTargets or $pOmitDeviceTargets) then lcg:participation-target-kind(.) else ''" />
        <xsl:choose>
            <!-- 20261211 Claude: a participation that identifies nobody is not referenced -->
            <xsl:when test="lcg:participation-is-empty(.)" />
            <!-- Returns the uuid for just the Organization because some references require Organization -->
            <xsl:when test="$pParticipantType = 'organization'">
                <xsl:choose>
                    <xsl:when test="cda:*/cda:representedOrganization">
                        <xsl:element name="{$pElementName}">
                            <xsl:element name="reference">
                                <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:*/cda:representedOrganization/@lcg:uuid" /></xsl:attribute>
                            </xsl:element>
                        </xsl:element>
                    </xsl:when>
                </xsl:choose>
            </xsl:when>
            <!-- person-only call sites: an Organization target becomes a reference to the companion
                 org-only PractitionerRole; a Device target is omitted -->
            <xsl:when test="$pPersonOnlyTargets and $vKind = 'org-direct'">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:*[cda:representedOrganization]/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <xsl:when test="$pPersonOnlyTargets and $vKind = 'org-routed'">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="(cda:assignedAuthor | cda:assignedEntity)[1]/cda:id[1]/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <xsl:when test="$vKind = 'device'" />
            <!-- Returns the uuid at ParticipantRole level -->
            <xsl:when test="cda:*/cda:assignedPerson">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:*[cda:assignedPerson]/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <!-- If there is only AuthoringDevice and no person Returns the uuid at the Device level -->
            <xsl:when test="cda:*/cda:assignedAuthoringDevice">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:*/cda:assignedAuthoringDevice/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <!-- If there is no Person or Device, just return the uuid at the Organization level -->
            <xsl:when test="cda:*/cda:representedOrganization">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:*/cda:representedOrganization/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <!-- otherwise this is an participant that references another participant -->
            <xsl:when test="cda:assignedAuthor">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:assignedAuthor/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
            <!-- otherwise this is an participant that references another participant -->
            <xsl:when test="cda:assignedEntity">
                <xsl:element name="{$pElementName}">
                    <xsl:element name="reference">
                        <xsl:attribute name="value">urn:uuid:<xsl:value-of select="cda:assignedEntity/@lcg:uuid" /></xsl:attribute>
                    </xsl:element>
                </xsl:element>
            </xsl:when>
        </xsl:choose>
    </xsl:template>

    <!-- TEMPLATE: get-closest-author: work up hierarchy and get closest author for resources that require an author (or whatever name) -->
    <xsl:template name="get-closest-author">
        <xsl:choose>
            <xsl:when test="cda:author">
                <xsl:copy-of select="cda:author" />
            </xsl:when>
            <!-- when there is nothing above, start looking further afield - check the containing section/author -->
            <xsl:when test="ancestor::cda:section/cda:author">
                <xsl:copy-of select="ancestor::cda:section/cda:author" />
            </xsl:when>
            <!-- when there is no section author - look at the ClinicalDocument/author -->
            <xsl:when test="/cda:ClinicalDocument/cda:author">
                <xsl:copy-of select="/cda:ClinicalDocument/cda:author" />
            </xsl:when>
        </xsl:choose>
    </xsl:template>

    <xsl:template name="get-author-uuid">
        <xsl:param name="pAuthor" />
        <xsl:choose>
            <!-- PractitionerRole -->
            <xsl:when test="$pAuthor/cda:assignedAuthor/cda:assignedPerson">
                <xsl:value-of select="$pAuthor/cda:assignedAuthor/@lcg:uuid" />
            </xsl:when>
            <!-- Organization -->
            <xsl:when test="$pAuthor/cda:assignedAuthor/cda:representedOrganization">
                <xsl:value-of select="$pAuthor/cda:assignedAuthor/cda:representedOrganization/@lcg:uuid" />
            </xsl:when>
            <!-- Device -->
            <xsl:when test="$pAuthor/cda:assignedAuthor/cda:assignedAuthoringDevice">
                <xsl:value-of select="$pAuthor/cda:assignedAuthor/cda:assignedAuthoringDevice/@lcg:uuid" />
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="$pAuthor/cda:assignedAuthor/@lcg:uuid" />
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A10): the uuid at which a resource actually
         exists for a participation that wraps an assignedEntity or a relatedEntity (legalAuthenticator,
         authenticator, dataEnterer, informant). The document-level reference sites used the assignedEntity's
         uuid whatever it contained, but a PractitionerRole is created there only when there is an
         assignedPerson, so an organization-only participant left a dangling reference although its Organization
         was in the bundle.
           person               -> the assignedEntity (PractitionerRole)
           organization only    -> the representedOrganization (Organization)
           relatedEntity        -> the relatedEntity, as before
           ids only (hollow)    -> the assignedEntity: the update-referenced-actor-uuids phase has already pointed
                                   it at the participation matched by id, or flagged it so an identifier-only
                                   Practitioner is created there -->
    <xsl:template name="get-participation-uuid">
        <xsl:param name="pParticipation" />
        <xsl:choose>
            <xsl:when test="$pParticipation/cda:assignedEntity/cda:assignedPerson">
                <xsl:value-of select="$pParticipation/cda:assignedEntity/@lcg:uuid" />
            </xsl:when>
            <xsl:when test="$pParticipation/cda:assignedEntity/cda:representedOrganization">
                <xsl:value-of select="$pParticipation/cda:assignedEntity/cda:representedOrganization/@lcg:uuid" />
            </xsl:when>
            <xsl:when test="$pParticipation/cda:assignedEntity">
                <xsl:value-of select="$pParticipation/cda:assignedEntity/@lcg:uuid" />
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="$pParticipation/cda:relatedEntity/@lcg:uuid" />
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template name="get-informant-uuid">
        <xsl:param name="pInformant" />
        <xsl:choose>
            <!-- AssignedEntity - Person -->
            <xsl:when test="$pInformant/cda:assignedEntity/cda:assignedPerson">
                <xsl:value-of select="$pInformant/cda:assignedEntity/@lcg:uuid" />
            </xsl:when>
            <!-- AssignedEntity - Organization -->
            <xsl:when test="$pInformant/cda:assignedEntity/cda:representedOrganization">
                <xsl:value-of select="$pInformant/cda:assignedEntity/cda:representedOrganization/@lcg:uuid" />
            </xsl:when>
            <!-- RelatedEntity - Person -->
            <xsl:when test="$pInformant/cda:relatedEntity/cda:relatedPerson">
                <xsl:value-of select="$pInformant/cda:relatedEntity/@lcg:uuid" />
            </xsl:when>
        </xsl:choose>
    </xsl:template>

    <xsl:template match="cda:ClinicalDocument" mode="currentIg">
        <xsl:choose>
            <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.15.2'">
                <xsl:value-of select="'eICR'" />
            </xsl:when>
            <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.1.2'">
                <xsl:value-of select="'RR'" />
            </xsl:when>
            <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.40.1.1.2'">
                <xsl:value-of select="'DentalConsultNote'" />
            </xsl:when>
            <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.40.1.1.1'">
                <xsl:value-of select="'DentalReferalNote'" />
            </xsl:when>
            <!-- Summarization of Episode Note -->
            <xsl:when test="
                    cda:templateId/@root = '2.16.840.1.113883.10.20.22.1.1'
                    or cda:templateId/@root = '2.16.840.1.113883.10.20.22.1.2'">
                <xsl:value-of select="'SOEN'" />
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="'NA'" />
            </xsl:otherwise>

        </xsl:choose>
    </xsl:template>

    <xsl:template name="get-profile-for-ig">
        <xsl:param name="pIg" />
        <xsl:param name="pResource" />
        <xsl:choose>
            <xsl:when test="$pIg = 'eICR'">
                <xsl:choose>
                    <xsl:when test="$pResource = 'Condition'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-condition'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Encounter'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/eicr-encounter'" />
                    </xsl:when>
                    <!-- 20260729 Claude: added Location. eicr-encounter constrains Encounter.location.location to
                         us-ph-location, so a Service Delivery Location participant (2.16.840.1.113883.10.20.22.4.32)
                         referenced from an Encounter has to carry that profile. It cannot come from
                         template-profile-mapping.xml: 4.32 is a plain C-CDA template used in non-eCR documents too,
                         where us-core-location is the right target, so the choice is IG-dependent and belongs here. -->
                    <xsl:when test="$pResource = 'Location'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-location'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Patient'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-patient'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'PractitionerRole'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-practitionerrole'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'ServiceRequest'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/eicr-servicerequest'" />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="'NA'" />
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:when>
            <xsl:when test="$pIg = 'RR'">
                <xsl:choose>
                    <xsl:when test="$pResource = 'Encounter'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/eicr-encounter'" />
                    </xsl:when>
                    <!-- 20260729 Claude: added Location - see the eICR branch above -->
                    <xsl:when test="$pResource = 'Location'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-location'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Patient'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-patient'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'PractitionerRole'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-practitionerrole'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'ServiceRequest'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/ecr/StructureDefinition/eicr-servicerequest'" />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="'NA'" />
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:when>
            <xsl:when test="$pIg = 'DentalConsultNote' or $pIg = 'DentalReferalNote'">
                <xsl:choose>
                    <xsl:when test="$pResource = 'Condition'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-condition'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Encounter'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-encounter'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Patient'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-patient'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'PractitionerRole'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-practitionerrole'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'ServiceRequest'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/dental-data-exchange/dental-servicerequest'" />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="'NA'" />
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:when>
            <xsl:otherwise>
                <xsl:choose>
                    <xsl:when test="$pResource = 'Condition'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-condition'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Encounter'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-encounter'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'Patient'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-patient'" />
                    </xsl:when>
                    <xsl:when test="$pResource = 'PractitionerRole'">
                        <xsl:value-of select="'http://hl7.org/fhir/us/core/StructureDefinition/us-core-practitionerrole'" />
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:value-of select="'NA'" />
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>
  
  <!-- TEMPLATE: get values out of cda:td and concat together -->
  <xsl:template match="cda:td" mode="textRefValue">
    <xsl:for-each select=".">
      <xsl:value-of select="concat(., '; ')" />
    </xsl:for-each>
  </xsl:template>

    <xsl:template match="." mode="base64">
        <xsl:call-template name="b64:encode">
            <xsl:with-param name="asciiString" select="text()" />
        </xsl:call-template>
    </xsl:template>

    <!--<xsl:template name="get-current-ig">
        <xsl:choose>
            <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2']">eICR</xsl:when>
            <xsl:when test="/cda:ClinicalDocument[cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.1.2']">RR</xsl:when>
        </xsl:choose>
    </xsl:template>-->

    <xsl:template name="get-substring-after-last">
        <xsl:param name="pString" />
        <xsl:param name="pDelimiter" />
        <xsl:choose>
            <xsl:when test="contains($pString, $pDelimiter)">
                <xsl:call-template name="get-substring-after-last">
                    <xsl:with-param name="pString" select="substring-after($pString, $pDelimiter)" />
                    <xsl:with-param name="pDelimiter" select="$pDelimiter" />
                </xsl:call-template>
            </xsl:when>
            <xsl:otherwise>
                <xsl:value-of select="$pString" />
            </xsl:otherwise>
        </xsl:choose>
    </xsl:template>

    <xsl:template name="breadcrumb-comment">
        <xsl:comment>
            <xsl:call-template name="breadcrumb-path-walker" />
        </xsl:comment>
    </xsl:template>

    <xsl:template name="breadcrumb-path-walker">
        <xsl:for-each select="parent::cda:*">
            <xsl:call-template name="breadcrumb-path-walker" />
        </xsl:for-each>
        <xsl:text>/</xsl:text>
        <xsl:value-of select="local-name(.)" />
        <xsl:for-each select="cda:id">
            <xsl:text>[cda:id</xsl:text>
            <xsl:if test="@root">
                <xsl:text>[@root="</xsl:text>
                <xsl:value-of select="@root" />
                <xsl:text>"]</xsl:text>
            </xsl:if>
            <xsl:if test="@extension">
                <xsl:text>[@extension="</xsl:text>
                <xsl:value-of select="@extension" />
                <xsl:text>"]</xsl:text>
            </xsl:if>
            <xsl:text>]</xsl:text>
        </xsl:for-each>
    </xsl:template>

</xsl:stylesheet>
