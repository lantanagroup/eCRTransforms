<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
    xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
    exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">
    
    <!-- (ODH) Subject (relatedSubject) to Base FHIR RelatedPerson -->
    <xsl:template match="cda:subject[preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.217']][cda:relatedSubject]" mode="bundle-entry">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>
    
    <xsl:template match="cda:informant[cda:relatedEntity]" mode="bundle-entry">
        <xsl:for-each select="cda:relatedEntity">
            <xsl:call-template name="create-bundle-entry" />
        </xsl:for-each>
    </xsl:template>
    
    <!-- (eICR) Person Participant to Base FHIR RelatedPerson -->
    <!-- 20260729 Claude: priority="1" makes this explicit. It already beat
         cda2fhir-PractitionerRole.xslt's generic cda:participant[cda:participantRole], but only because this file is
         included after it - Saxon was reporting XTDE0540 and resolving the tie by declaration order. No behaviour
         change; it just no longer depends on include order. -->
    <xsl:template match="cda:participant[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.4.6']]" mode="bundle-entry" priority="1">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>
    
    <!-- (eICR) Animal Participant to Base FHIR RelatedPerson -->
    <!-- 20260729 Claude: priority="1" makes this explicit. It already beat
         cda2fhir-PractitionerRole.xslt's generic cda:participant[cda:participantRole], but only because this file is
         included after it - Saxon was reporting XTDE0540 and resolving the tie by declaration order. No behaviour
         change; it just no longer depends on include order. -->
    <xsl:template match="cda:participant[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.4.5']]" mode="bundle-entry" priority="1">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>
    
    <!-- (eICR) Person Participant to Base FHIR RelatedPerson -->
    <xsl:template match="cda:participant[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.4.6']]">
        <RelatedPerson>
            <xsl:comment>cda:participant (Person Participant)</xsl:comment>
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <xsl:apply-templates select="cda:participantRole/cda:playingEntity/cda:name" />
            <xsl:apply-templates select="cda:participantRole/cda:playingEntity/sdtc:birthTime" />
        </RelatedPerson>
    </xsl:template>
    
    <!-- 20261124 Claude (re-trace finding RT-A13): priority="1". This match tied with the generic
         cda:participant[cda:associatedEntity] in cda2fhir-PractitionerRole.xslt (XTDE0540 ambiguous rule
         match); it won only because of include order. -->
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-C18): the caregiver participant of a C-CDA
         Caregiver Characteristics observation (22.4.72) fell to the generic participant path, which builds a
         PractitionerRole and only when the role holds an assignedPerson, associatedPerson or informationRecipient.
         A participantRole cannot hold any of those, so nothing was created and Observation.focus dangled. A
         caregiver is not a practitioner: it is now a RelatedPerson.
           patient      = the patient the observation is about
           relationship = v3-RoleClass CAREGIVER (the participantRole classCode), then participantRole/code
                          when the sender gives one
           name         = participantRole/playingEntity/name
           telecom, address = participantRole/telecom, participantRole/addr
           period       = participant/time
         Only the classCode is required by the template, so a bare caregiver gives patient and relationship. -->
    <xsl:template
        match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.72']/cda:participant[@typeCode = 'IND'][cda:participantRole/@classCode = 'CAREGIVER']"
        mode="bundle-entry" priority="5">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>

    <xsl:template
        match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.72']/cda:participant[@typeCode = 'IND'][cda:participantRole/@classCode = 'CAREGIVER']"
        priority="5">
        <RelatedPerson>
            <xsl:comment>cda:participant (CAREGIVER)</xsl:comment>
            <xsl:apply-templates select="cda:participantRole/cda:id[not(@nullFlavor)]" />
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <relationship>
                <coding>
                    <system value="http://terminology.hl7.org/CodeSystem/v3-RoleClass" />
                    <code value="CAREGIVER" />
                    <display value="caregiver" />
                </coding>
            </relationship>
            <xsl:apply-templates select="cda:participantRole/cda:code[@code][not(@nullFlavor)]">
                <xsl:with-param name="pElementName">relationship</xsl:with-param>
            </xsl:apply-templates>
            <xsl:apply-templates select="cda:participantRole/cda:playingEntity/cda:name[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:participantRole/cda:telecom[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:participantRole/cda:addr[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:time[@value or cda:low or cda:high]" mode="period" />
        </RelatedPerson>
    </xsl:template>

    <xsl:template match="cda:participant[cda:associatedEntity[@classCode = 'NOK']]" mode="bundle-entry" priority="1">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>

    <!-- 20260727 Claude: This template was dead code (mode="relatedPerson-entry" was never invoked anywhere); it is now
         invoked from cda2fhir-Patient.xslt's recordTarget bundle-entry template so the Patient.link references it
         supports actually resolve. Fixes applied while resurrecting it:
         (1) the RelatedPerson previously pulled identifiers/name/gender/birthTime from //cda:patientRole (the DOCUMENT
             patient), not the related subject - now sourced from the related subject itself;
         (2) RelatedPerson.patient must reference the patient this person is related to (the record patient), not the
             related subject's own Patient resource;
         (3) added a seealso link on the related subject's Patient pointing at its RelatedPerson (FHIR's "same actual
             person" link semantics);
         (4) removed two unused variables and fixed the @lsc:uuid typo in the comment below -->
    <xsl:template match="cda:section" mode="relatedPerson-entry">
        <xsl:for-each select="cda:entry/cda:organizer/cda:subject/cda:relatedSubject[@classCode = 'PRS']">
            <entry>
                <!-- Using cda:subject/@lcg:uuid here to avoid a conflict with RelatedPerson below, which uses the uuid on relatedSubject -->
                <fullUrl value="urn:uuid:{cda:subject/@lcg:uuid}" />
                <resource>
                    <Patient>
                        <xsl:call-template name="generate-text-patient2" />
                        <xsl:for-each select="cda:subject/sdtc:id">
                            <identifier>
                                <system>
                                    <xsl:attribute name="value" select="concat('urn:oid:', @root)" />
                                </system>
                                <!-- 20260824 Claude (B1): only emit <value> when @extension is
                                     present - an id with @root only would emit value="".
                                     Identifier with system only is valid. Same pattern in the
                                     RelatedPerson block below. -->
                                <xsl:if test="@extension">
                                    <value>
                                        <xsl:attribute name="value" select="@extension" />
                                    </value>
                                </xsl:if>
                            </identifier>
                        </xsl:for-each>
                        <xsl:apply-templates select="cda:subject/cda:name" />
                        <xsl:apply-templates select="cda:subject/cda:administrativeGenderCode" />
                        <xsl:apply-templates select="cda:subject/cda:birthTime" />
                        <link>
                            <other>
                                <reference value="urn:uuid:{@lcg:uuid}" />
                            </other>
                            <type value="seealso" />
                        </link>
                    </Patient>
                </resource>
            </entry>
            <entry>
                <fullUrl value="urn:uuid:{@lcg:uuid}" />
                <resource>
                    <RelatedPerson>
                        <xsl:for-each select="cda:subject/sdtc:id">
                            <identifier>
                                <system>
                                    <xsl:attribute name="value" select="concat('urn:oid:', @root)" />
                                </system>
                                <xsl:if test="@extension">
                                    <value>
                                        <xsl:attribute name="value" select="@extension" />
                                    </value>
                                </xsl:if>
                            </identifier>
                        </xsl:for-each>
                        <patient>
                            <reference value="urn:uuid:{/cda:ClinicalDocument/cda:recordTarget[1]/@lcg:uuid}" />
                        </patient>
                        <xsl:apply-templates select="cda:code">
                            <xsl:with-param name="pElementName">relationship</xsl:with-param>
                        </xsl:apply-templates>
                        <xsl:apply-templates select="cda:subject/cda:name" />
                        <xsl:apply-templates select="cda:subject/cda:administrativeGenderCode" />
                        <xsl:apply-templates select="cda:subject/cda:birthTime" />
                    </RelatedPerson>
                </resource>
            </entry>
        </xsl:for-each>
    </xsl:template>

    <xsl:template name="generate-text-patient2">
        <text>
            <status value="generated" />
            <div xmlns="http://www.w3.org/1999/xhtml">
                <xsl:for-each select="cda:subject/cda:name[not(@nullFlavor)]">
                    <xsl:choose>
                        <xsl:when test="position() = 1">
                            <h1><xsl:value-of select="cda:family" />, <xsl:value-of select="cda:given" /></h1>
                        </xsl:when>
                        <xsl:otherwise>
                            <p>Alternate name: <xsl:value-of select="cda:family" />, <xsl:value-of select="cda:given" /></p>
                        </xsl:otherwise>
                    </xsl:choose>
                </xsl:for-each>

                <xsl:for-each select="cda:subject/cda:administrativeGenderCode[not(@nullFlavor)]">
                    <p>Gender: <xsl:value-of select="@code" /></p>
                </xsl:for-each>
                <!-- 20260727 Claude: removed unused $vTest variable -->
                <xsl:for-each select="cda:subject/cda:birthTime[not(@nullFlavor)]">
                    <p>Birthdate: <xsl:value-of select="lcg:cdaTS2date(@value)" /></p>
                </xsl:for-each>

            </div>
        </text>
    </xsl:template>

    <!-- (eICR) Animal Participant to Base FHIR RelatedPerson with extension -->
    <!--http://hl7.org/fhir/StructureDefinition/practitioner-animalSpecies-->
    <xsl:template match="cda:participant[cda:templateId[@root = '2.16.840.1.113883.10.20.15.2.4.5']]">
        <RelatedPerson>
            <xsl:comment>cda:participant (Animal Participant)</xsl:comment>
            <extension url="http://hl7.org/fhir/StructureDefinition/practitioner-animalSpecies">
                <xsl:apply-templates select="cda:participantRole/cda:playingEntity/cda:code">
                    <xsl:with-param name="pElementName">valueCodeableConcept</xsl:with-param>
                </xsl:apply-templates>
            </extension>
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <xsl:choose>
                <xsl:when test="cda:participantRole/cda:playingEntity/cda:code/cda:originalText">
                    <name>
                        <text>
                            <xsl:attribute name="value" select="cda:participantRole/cda:playingEntity/cda:code/cda:originalText" />
                        </text>
                    </name>
                </xsl:when>
                <xsl:when test="cda:participantRole/cda:playingEntity/cda:code/@displayName">
                    <name>
                        <text>
                            <xsl:attribute name="value" select="cda:participantRole/cda:playingEntity/cda:code/@displayName" />
                        </text>
                    </name>
                </xsl:when>

            </xsl:choose>
        </RelatedPerson>
    </xsl:template>

    <!-- 20261211 Claude (SG decision 2026-12-11, option 1): header participants of type IND that are people.
         Only next of kin (RelatedPerson, below) and emergency contacts (Patient.contact) were handled; every
         other class fell to the generic participant path in cda2fhir-PractitionerRole.xslt, so a relative
         (classCode PRS) or guarantor (GUAR) became a PractitionerRole and Practitioner that nothing referenced
         (orphan entries, a validator error). Now:
           - a person who is not a healthcare provider is a RelatedPerson
               patient      = the document patient
               relationship = v3-RoleClass (the associatedEntity classCode), then associatedEntity/code
                              when the sender gives a code
               name, telecom, address = associatedPerson/name, associatedEntity/telecom, associatedEntity/addr
               period       = participant/time
           - a healthcare provider (classCode PROV or ASSIGNED) stays a PractitionerRole and Practitioner
           - both are referenced from Encounter.participant (cda2fhir-Encounter.xslt), as next of kin are.
         Next of kin keep their existing template and fixed Next-of-Kin relationship. -->
    <xsl:function name="lcg:isHeaderPersonParticipant" as="xs:boolean">
        <xsl:param name="pParticipant" as="element()" />
        <xsl:sequence
            select="exists($pParticipant[self::cda:participant][parent::cda:ClinicalDocument][@typeCode = 'IND'][not(@nullFlavor)][cda:associatedEntity[cda:associatedPerson][not(@classCode = ('ECON', 'NOK'))]])" />
    </xsl:function>

    <xsl:function name="lcg:isHeaderRelatedPersonParticipant" as="xs:boolean">
        <xsl:param name="pParticipant" as="element()" />
        <xsl:sequence select="lcg:isHeaderPersonParticipant($pParticipant) and not($pParticipant/cda:associatedEntity/@classCode = ('PROV', 'ASSIGNED'))" />
    </xsl:function>

    <xsl:template match="cda:ClinicalDocument/cda:participant[lcg:isHeaderRelatedPersonParticipant(.)]" mode="bundle-entry" priority="2">
        <xsl:call-template name="create-bundle-entry" />
    </xsl:template>

    <xsl:template match="cda:ClinicalDocument/cda:participant[lcg:isHeaderRelatedPersonParticipant(.)]" priority="2">
        <xsl:variable name="vClass" select="cda:associatedEntity/@classCode" />
        <RelatedPerson>
            <xsl:comment>cda:participant (<xsl:value-of select="$vClass" />)</xsl:comment>
            <xsl:apply-templates select="cda:associatedEntity/cda:id[not(@nullFlavor)]" />
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <xsl:if test="$vClass">
                <relationship>
                    <coding>
                        <system value="http://terminology.hl7.org/CodeSystem/v3-RoleClass" />
                        <code value="{$vClass}" />
                        <!-- display only for the classes C-CDA allows here (INDRoleclassCodes) -->
                        <xsl:choose>
                            <xsl:when test="$vClass = 'PRS'"><display value="personal relationship" /></xsl:when>
                            <xsl:when test="$vClass = 'GUAR'"><display value="guarantor" /></xsl:when>
                            <xsl:when test="$vClass = 'AGNT'"><display value="agent" /></xsl:when>
                            <xsl:when test="$vClass = 'CAREGIVER'"><display value="caregiver" /></xsl:when>
                        </xsl:choose>
                    </coding>
                </relationship>
            </xsl:if>
            <xsl:apply-templates select="cda:associatedEntity/cda:code[@code][not(@nullFlavor)]">
                <xsl:with-param name="pElementName">relationship</xsl:with-param>
            </xsl:apply-templates>
            <xsl:apply-templates select="cda:associatedEntity/cda:associatedPerson/cda:name[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:associatedEntity/cda:telecom[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:associatedEntity/cda:addr[not(@nullFlavor)]" />
            <xsl:apply-templates select="cda:time[@value or cda:low or cda:high]" mode="period" />
        </RelatedPerson>
    </xsl:template>

    <!-- NOK Person Participant to Base FHIR RelatedPerson -->
    <xsl:template match="cda:participant[cda:associatedEntity[@classCode = 'NOK']]">
        <RelatedPerson>
            <xsl:comment>cda:participant (NOK)</xsl:comment>
            <!-- 20261124 Claude (RT-A13): identifier moved up. FHIR XML fixes the element order
                 (identifier, patient, relationship, name, telecom, address); it came after relationship. -->
            <xsl:apply-templates select="cda:associatedEntity/cda:id" />
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <relationship>
                <coding>
                    <system value="http://terminology.hl7.org/CodeSystem/v2-0131" />
                    <code value="N" />
                    <display value="Next-of-Kin" />
                </coding>
            </relationship>
            <xsl:apply-templates select="cda:associatedEntity/cda:code">
                <xsl:with-param name="pElementName">relationship</xsl:with-param>
            </xsl:apply-templates>

            <xsl:apply-templates select="cda:associatedEntity/cda:associatedPerson/cda:name" />
            <xsl:apply-templates select="cda:associatedEntity/cda:telecom" />
            <xsl:apply-templates select="cda:associatedEntity/cda:addr" />
        </RelatedPerson>
    </xsl:template>
    
    <!-- Observation/subject in an ODH template to Base FHIR RelatedPerson -->
    <xsl:template match="cda:subject[preceding-sibling::cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.217']][cda:relatedSubject]">
        <RelatedPerson>
            <xsl:comment>ODH RelatedSubject</xsl:comment>
            <!-- patient -->
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <!-- relationship -->
            <xsl:apply-templates select="cda:relatedSubject/cda:code">
                <xsl:with-param name="pElementName">relationship</xsl:with-param>
            </xsl:apply-templates>
        </RelatedPerson>
    </xsl:template>


    <!-- informant/relatedEntity to Base FHIR RelatedPerson -->
    <xsl:template match="cda:relatedEntity">
        <RelatedPerson>
            <xsl:comment>cda:informant/cda:relatedPerson</xsl:comment>
            <xsl:call-template name="subject-reference">
                <xsl:with-param name="pElementName">patient</xsl:with-param>
            </xsl:call-template>
            <xsl:apply-templates select="cda:code">
                <xsl:with-param name="pElementName">relationship</xsl:with-param>
            </xsl:apply-templates>
            <xsl:apply-templates select="cda:id" />
            <xsl:apply-templates select="cda:relatedPerson/cda:name" />
            <xsl:apply-templates select="cda:telecom" />
            <xsl:apply-templates select="cda:addr" />
        </RelatedPerson>
    </xsl:template>
</xsl:stylesheet>
