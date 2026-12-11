<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">
  <!-- Put CDA participants with nowhere to go in FHIR in Provenance resource -->
  <!-- ClinicalDocument level participants -->
  <!-- 20260427 SG: Add author -->
  <xsl:template
    match="cda:author[parent::cda:ClinicalDocument] | cda:dataEnterer | cda:informant[parent::cda:ClinicalDocument] | cda:legalAuthenticator[sdtc:signatureText] | cda:authenticator[sdtc:signatureText] | cda:encounterParticipant | cda:performer[parent::cda:serviceEvent[cda:code[@code = 'PHC1464']]]"
    mode="provenance">
    <entry>
      <fullUrl value="urn:uuid:{@lcg:uuid}" />
      <resource>
        <!-- fill some variables that we may need to use in two places -->
        <Provenance>
          <!-- target -->
          <target>
            <reference value="urn:uuid:{/cda:ClinicalDocument/@lcg:uuid}" />
          </target>
          <!-- recorded -->
          <!-- 20261124 Claude (SG decision 2026-11-24, finding RT-D1): the tests below (here and in the
               two other Provenance templates in this file) now ask for a time that mode="instant" can
               render (@value, low or center), not just a time element. A time that is present but
               null-flavored used to be chosen and then render nothing, leaving Provenance.recorded
               (1..1) out; it now falls through to ClinicalDocument/effectiveTime like a missing time. -->
          <xsl:choose>
            <xsl:when test="cda:time[@value or cda:low/@value or cda:center/@value]">
              <xsl:apply-templates select="cda:time" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:when>
            <xsl:when test="cda:relatedEntity/cda:time[@value or cda:low/@value or cda:center/@value]">
              <xsl:apply-templates select="cda:relatedEntity/cda:time" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:when>
            <xsl:otherwise>
              <xsl:apply-templates select="/cda:ClinicalDocument/cda:effectiveTime" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:otherwise>
          </xsl:choose>
          <!-- agent -->
          <agent>
            <!-- type -->
            <type>
              <coding>
                <xsl:choose>
                  <xsl:when test="self::cda:dataEnterer">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="enterer" />
                  </xsl:when>
                  <xsl:when test="self::cda:informant">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="informant" />
                  </xsl:when>
                  <xsl:when test="self::cda:legalAuthenticator">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="legal" />
                  </xsl:when>
                  <xsl:when test="self::cda:authenticator">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="attester" />
                  </xsl:when>
                  <xsl:when test="self::cda:performer">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="performer" />
                  </xsl:when>
                  <xsl:when test="self::cda:encounterParticipant[@typeCode]">
                    <system value="http://terminology.hl7.org/CodeSystem/v3-ParticipationType" />
                    <code value="{@typeCode}" />
                  </xsl:when>
                  <!-- 20260427 SG: Added for data augmentation -->
                  <xsl:when test="self::cda:author">
                    <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                    <code value="author" />
                  </xsl:when>
                </xsl:choose>
              </coding>
            </type>
            <!-- role -->
            <!-- who -->
            <who>
              <xsl:choose>
                <xsl:when test="self::cda:author">
                  <xsl:variable name="vAuthorUUID">
                    <xsl:call-template name="get-author-uuid">
                      <xsl:with-param name="pAuthor" select="." />
                    </xsl:call-template>
                  </xsl:variable>
                  <reference value="urn:uuid:{$vAuthorUUID}" />
                </xsl:when>
                <xsl:otherwise>
                  <!-- 20261124 Claude (RT-A10): was the assignedEntity / relatedEntity uuid as is; see
                       get-participation-uuid in c-to-fhir-utility.xslt -->
                  <xsl:variable name="vParticipationUUID">
                    <xsl:call-template name="get-participation-uuid">
                      <xsl:with-param name="pParticipation" select="." />
                    </xsl:call-template>
                  </xsl:variable>
                  <reference value="urn:uuid:{$vParticipationUUID}" />
                </xsl:otherwise>

              </xsl:choose>
            </who>
          </agent>
          <!-- signature -->
          <xsl:for-each select="sdtc:signatureText">
            <signature>
              <type>
                <system value="urn:iso-astm:E1762-95:2013" />
                <code value="1.2.840.10065.1.12.1.5" />
                <display value="Verification Signature" />
              </type>
              <!-- 20261124 Claude (RT-D1): Signature.when is 1..1; same fall-back as recorded -->
              <xsl:apply-templates select="(preceding-sibling::cda:time[@value or cda:low/@value or cda:center/@value], /cda:ClinicalDocument/cda:effectiveTime)[1]" mode="instant">
                <xsl:with-param name="pElementName">when</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
              <who>
                <!-- 20261124 Claude (RT-A10): same routing as agent.who above -->
                <xsl:variable name="vSignerUUID">
                  <xsl:call-template name="get-participation-uuid">
                    <xsl:with-param name="pParticipation" select="parent::*" />
                  </xsl:call-template>
                </xsl:variable>
                <reference value="urn:uuid:{$vSignerUUID}" />
              </who>
              <targetFormat value="application/cda+xml" />
              <sigFormat value="{@mediaType}" />
              <data value="{.}" />
            </signature>
          </xsl:for-each>
        </Provenance>
      </resource>
    </entry>
  </xsl:template>
  <!-- 20261211 Claude (SG decision 2026-12-11, option 2): no Provenance for a participation that identifies
       nobody (lcg:participation-is-empty in c-to-fhir-utility.xslt). Its only agent would reference a
       resource that is never created. -->
  <xsl:template match="cda:*[lcg:participation-is-empty(.)]" mode="provenance" priority="10" />
  <!-- Entry-level participants -->
  <xsl:template match="cda:author | cda:performer | cda:informant" mode="provenance">
    <xsl:param name="pTargetUUID" />
    <!-- 20261125 Claude (SG decision 2026-11-25, re-trace finding RT-A12): when the target is one element inside
         the resource (a Composition.section, for a section author) this is that element's id; it is written in
         the HL7 targetElement extension on the target reference. -->
    <xsl:param name="pTargetElementId" />
    <entry>
      <fullUrl value="urn:uuid:{@lcg:uuid}" />
      <resource>
        <Provenance>
          <!-- target/reference -->
          <xsl:choose>
            <!-- when we've passed in a specific uuid, use that -->
            <xsl:when test="string-length($pTargetUUID) > 0">
              <target>
                <xsl:if test="string-length($pTargetElementId) > 0">
                  <extension url="http://hl7.org/fhir/StructureDefinition/targetElement">
                    <valueUri value="{$pTargetElementId}" />
                  </extension>
                </xsl:if>
                <reference value="urn:uuid:{$pTargetUUID}" />
              </target>
            </xsl:when>
            <!-- When this is contained in a Problem Concern Act, because the Problem Concern Act doesn't have a target in FHIR,
                                 set the target to any contained Problem Observations -->
            <xsl:when test="parent::cda:act/cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.3']">
              <xsl:for-each select="following-sibling::cda:entryRelationship/cda:observation[cda:templateId[@root = '2.16.840.1.113883.10.20.22.4.4']]">
                <target>
                  <reference value="urn:uuid:{@lcg:uuid}" />
                </target>
              </xsl:for-each>
            </xsl:when>
            <xsl:otherwise>
              <target>
                <reference value="urn:uuid:{parent::cda:*/@lcg:uuid}" />
              </target>
            </xsl:otherwise>
          </xsl:choose>
          <xsl:choose>
            <xsl:when test="cda:time[@value or cda:low/@value or cda:center/@value]">
              <xsl:apply-templates select="cda:time" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:when>
            <xsl:otherwise>
              <xsl:apply-templates select="/cda:ClinicalDocument/cda:effectiveTime" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:otherwise>
          </xsl:choose>
          <!-- 20260423 SG: Added for Data Augmentation (author.functionCode)  -->
          <!-- activity -->
          <xsl:apply-templates select="cda:functionCode">
            <xsl:with-param name="pElementName">activity</xsl:with-param>
          </xsl:apply-templates>
          <!-- agent -->
          <agent>
            <!-- type -->
            <type>
              <coding>
                <system value="http://terminology.hl7.org/CodeSystem/provenance-participant-type" />
                <xsl:choose>
                  <xsl:when test="self::cda:author">
                    <code value="author" />
                  </xsl:when>
                  <xsl:when test="self::cda:performer">
                    <code value="performer" />
                  </xsl:when>
                  <xsl:when test="self::cda:informant">
                    <code value="informant" />
                  </xsl:when>
                </xsl:choose>
              </coding>
            </type>
            <!-- role -->
            <!-- who -->
            <who>
              <xsl:choose>
                <xsl:when test="self::cda:author">
                  <xsl:variable name="vAuthorUUID">
                    <xsl:call-template name="get-author-uuid">
                      <xsl:with-param name="pAuthor" select="." />
                    </xsl:call-template>
                  </xsl:variable>
                  <reference value="urn:uuid:{$vAuthorUUID}" />
                </xsl:when>
                <xsl:when test="self::cda:performer">
                  <reference value="urn:uuid:{cda:assignedEntity/@lcg:uuid}" />
                </xsl:when>
                <xsl:when test="self::cda:informant">
                  <!-- 20261211 Claude (SG decision 2026-12-11, option 1): was get-informant-uuid, which returns
                       nothing for an assignedEntity with only ids, so who was the empty "urn:uuid:". Same
                       routing as the document-level informant (RT-A10): person, organization only, ids only
                       (the identifier-only Practitioner) or relatedEntity. -->
                  <xsl:variable name="vInformantUUID">
                    <xsl:call-template name="get-participation-uuid">
                      <xsl:with-param name="pParticipation" select="." />
                    </xsl:call-template>
                  </xsl:variable>
                  <reference value="urn:uuid:{$vInformantUUID}" />
                </xsl:when>
              </xsl:choose>
            </who>
          </agent>
        </Provenance>
      </resource>
    </entry>
  </xsl:template>
  <!-- Provenance resource for the transform relatedDocuments -->
  <xsl:template match="cda:relatedDocument[@typeCode = 'XFRM']" mode="provenance">
    <entry>
      <fullUrl value="urn:uuid:{cda:parentDocument/@lcg:uuid}" />
      <resource>
        <!-- fill some variables that we may need to use in two places -->
        <Provenance>
          <!-- target -->
          <target>
            <reference value="urn:uuid:{/cda:ClinicalDocument/@lcg:uuid}" />
          </target>
          <!-- recorded -->
          <xsl:choose>
            <xsl:when test="cda:time[@value or cda:low/@value or cda:center/@value]">
              <xsl:apply-templates select="cda:time" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:when>
            <xsl:when test="cda:relatedEntity/cda:time[@value or cda:low/@value or cda:center/@value]">
              <xsl:apply-templates select="cda:relatedEntity/cda:time" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:when>
            <xsl:otherwise>
              <xsl:apply-templates select="/cda:ClinicalDocument/cda:effectiveTime" mode="instant">
                <xsl:with-param name="pElementName">recorded</xsl:with-param>
                <xsl:with-param name="pDataType">instant</xsl:with-param>
              </xsl:apply-templates>
            </xsl:otherwise>
          </xsl:choose>
          <!-- agent -->
          <agent>
            <!-- who -->
            <who>
              <xsl:choose>
                <xsl:when test="cda:parentDocument/cda:id/@assigningAuthorityName">
                  <display value="{cda:parentDocument/cda:id/@assigningAuthorityName}" />
                </xsl:when>
                <xsl:otherwise>
                  <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
                    <valueCode value="unknown" />
                  </extension>
                </xsl:otherwise>
              </xsl:choose>
            </who>
          </agent>
          <entity>
            <role value="derivation" />
            <what>
              <reference value="urn:uuid:{@lcg:uuid}" />
            </what>
          </entity>
        </Provenance>
      </resource>
    </entry>
  </xsl:template>
  <!-- Provenance resource for the CDA Document -->
  <xsl:template match="cda:ClinicalDocument" mode="provenance">
    <entry>
      <!-- Creating to get an extra lcg:uuid -->
      <xsl:variable name="vNodeExtraUUID">
        <xsl:variable name="vExtraNode">
          <cda:nodeProvenanceCDADocument />
        </xsl:variable>
        <xsl:apply-templates select="$vExtraNode" mode="add-uuids" />
      </xsl:variable>
      <fullUrl value="urn:uuid:{$vNodeExtraUUID/cda:nodeProvenanceCDADocument/@lcg:uuid}" />
      <resource>
        <Provenance>
          <!-- target -->
          <target>
            <reference value="urn:uuid:{@lcg:uuid}" />
          </target>
          <!-- recorded -->
          <xsl:apply-templates select="cda:effectiveTime" mode="instant">
            <xsl:with-param name="pElementName">recorded</xsl:with-param>
            <xsl:with-param name="pDataType">instant</xsl:with-param>
          </xsl:apply-templates>
          <!-- agent -->
          <agent>
            <!-- who -->
            <who>
              <display value="cda-to-fhir-transform" />
            </who>
          </agent>
          <!-- 20260729 Claude: Fix - when the CDA has no setId this emitted a dangling empty reference (urn:uuid:);
               entity is optional in Provenance, so only emit it when setId exists (same setId-absent guard as the
               DocumentReference manual-bundle-entry fix) -->
          <xsl:if test="cda:setId">
            <entity>
              <role value="derivation" />
              <what>
                <reference value="urn:uuid:{cda:setId/@lcg:uuid}" />
              </what>
            </entity>
          </xsl:if>
        </Provenance>
      </resource>
    </entry>
  </xsl:template>
</xsl:stylesheet>
