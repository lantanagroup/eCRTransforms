<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

  <xsl:template match="cda:custodian" mode="bundle-entry">
    <xsl:for-each select="cda:assignedCustodian/cda:representedCustodianOrganization">
      <xsl:apply-templates select="." mode="bundle-entry" />
    </xsl:for-each>
  </xsl:template>

  <xsl:template
    match="cda:representedCustodianOrganization | cda:representedOrganization | cda:receivedOrganization | cda:providerOrganization | cda:manufacturerOrganization | cda:serviceProviderOrganization"
    mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />
  </xsl:template>

  <!-- 20260729 Claude: A LOC participant is a place or an organization - never a PractitionerRole - but every one of
       them also has a participantRole, so they all matched cda2fhir-PractitionerRole.xslt's generic
       cda:participant[cda:participantRole] at equal default priority. Saxon reported XTDE0540 and broke the tie by
       declaration order; PractitionerRole is included last, so it won, and its path emits a resource only when there
       is an assignedPerson/associatedPerson. A LOC participant has neither, so the participant was silently dropped.
       That is how the three RR agencies (15.2.4.1/.2/.3) went missing from every RR bundle, and the same fate awaited
       any other LOC participant reachable from cda2fhir-Bundle.xslt's global dispatch.

       Rather than keep adding templateId-specific escapes, the precedence is now stated explicitly:
         priority 2  cda2fhir-Location.xslt   - the specific location templates (15.2.4.4, and 4.32 on participantRole)
         priority 1  here                     - the generic LOC -> Organization fallback
         priority 0  cda2fhir-PractitionerRole - generic participant[participantRole], now never reached for LOC
       15.2.4.4 no longer needs excluding by hand: Location.xslt outranks this template instead. Note that
       cda2fhir-Bundle.xslt's dispatch already filters out participantRole/@classCode SDLOC and TERR, so Service
       Delivery Locations reach Location.xslt through the Procedure/Encounter fan-out rather than through here.

       Verified across 14 documents (10 fixtures, 3 real samples, 1 probe) with UUIDs normalised: output is unchanged
       except that previously-dropped LOC participants now appear as Organization resources, and all four XTDE0540
       warnings are gone. -->
  <xsl:template match="cda:participant[@typeCode = 'LOC']" mode="bundle-entry" priority="1">
    <xsl:call-template name="create-bundle-entry" />
  </xsl:template>

  <!-- Participant inside an [ODH R1] Past or Present Occupation Observation  -->
  <!-- 20260729 Claude: Fix - priority="1", exactly the same defect as the LOC participants above and found by the same
       analysis. This ODH employer participant also carries a participantRole, so it tied with
       cda2fhir-PractitionerRole.xslt's generic cda:participant[cda:participantRole]; Organization is included BEFORE
       PractitionerRole, so PractitionerRole won, and its path needs a person the employer participant does not have.
       No Organization was emitted, which left the odh-Employer-extension's reference DANGLING - verified as the only
       dangling reference in samples/cda/xspec-test-files/XSPEC_eICR-CDA-001_R3_1.xml before this fix. -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.217']/cda:participant[@typeCode = 'IND']" mode="bundle-entry" priority="1">
    <xsl:call-template name="create-bundle-entry" />
  </xsl:template>

  <xsl:template match="cda:custodian" mode="reference">
    <xsl:for-each select="cda:assignedCustodian/cda:representedCustodianOrganization">
      <xsl:apply-templates select="." mode="reference" />
    </xsl:for-each>
  </xsl:template>

  <xsl:template match="cda:custodian">
    <xsl:for-each select="cda:assignedCustodian/cda:representedCustodianOrganization">
      <xsl:apply-templates select="." />
    </xsl:for-each>
  </xsl:template>

  <xsl:template
    match="cda:representedCustodianOrganization | cda:representedOrganization | cda:scopingOrganization | cda:receivedOrganization | cda:serviceProviderOrganization | cda:providerOrganization | cda:manufacturerOrganization">
    <xsl:call-template name="create-organization" />
  </xsl:template>

  <!-- Organization from participant of type LOC -->
  <!-- 20260729 Claude: match widened from the three RR agency templateIds to any LOC participant, and given
       priority="1" to sit below cda2fhir-Location.xslt's priority="2" body template. This activates the
       <xsl:otherwise> branch below, which already called add-participant-meta for the non-agency case and had been
       unreachable since the match only admitted the three agencies. Without this the widened bundle-entry template
       above would emit an entry with no matching body template, so built-in rules would copy text into <resource>. -->
  <xsl:template match="cda:participant[@typeCode = 'LOC']" priority="1">
    <Organization>
      <xsl:choose>
        <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.4.1'">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/rr-routing-entity-organization" />
          </meta>
        </xsl:when>
        <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.4.2'">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/rr-responsible-agency-organization" />
          </meta>
        </xsl:when>
        <xsl:when test="cda:templateId/@root = '2.16.840.1.113883.10.20.15.2.4.3'">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/rr-rules-authoring-agency-organization" />
          </meta>
        </xsl:when>
        <xsl:otherwise>
          <xsl:call-template name="add-participant-meta" />
        </xsl:otherwise>

      </xsl:choose>
      <xsl:comment>participant[LOC]</xsl:comment>
      <xsl:choose>
        <xsl:when test="cda:participantRole/cda:id">
          <xsl:apply-templates select="cda:participantRole/cda:id" />
        </xsl:when>
      </xsl:choose>
      <active value="true" />

      <!-- Adding type -->
      <xsl:apply-templates select="cda:participantRole/cda:code">
        <xsl:with-param name="pElementName" select="'type'" />
      </xsl:apply-templates>

      <xsl:if test="cda:participantRole/cda:playingEntity/cda:name/text()">
        <name value="{cda:participantRole/cda:playingEntity/cda:name}" />
      </xsl:if>
      <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:participantRole/cda:telecom" /></xsl:call-template>
      <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:participantRole/cda:addr" /></xsl:call-template>
    </Organization>
  </xsl:template>

  <!-- Organization from Participant inside an [ODH R1] Past or Present Occupation Observation  -->
  <xsl:template match="cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.217']/cda:participant[@typeCode = 'IND']">
    <!-- MD: Check IG -->
    <!--<xsl:variable name="vCurrentIg">
            <xsl:call-template name="get-current-ig" />
        </xsl:variable>-->

    <Organization>
      <!-- MD: for eICR Organization using us-ph-organization profile -->
      <xsl:choose>
        <xsl:when test="$gvCurrentIg = 'eICR'">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-organization" />
          </meta>
        </xsl:when>
      </xsl:choose>
      <xsl:choose>
        <xsl:when test="cda:participantRole/cda:id">
          <xsl:apply-templates select="cda:participantRole/cda:id" />
        </xsl:when>
        <!-- identifier isn't a required field, so remove this -->
        <!--<xsl:otherwise>
                    <identifier>
                        <system value="urn:ietf:rfc:3986" />
                        <value value="urn:uuid:{@lcg:uuid}" />
                    </identifier>
                </xsl:otherwise>-->
      </xsl:choose>
      <active value="true" />

      <!-- Adding type -->
      <xsl:apply-templates select="cda:participantRole/cda:code">
        <xsl:with-param name="pElementName" select="'type'" />
      </xsl:apply-templates>

      <xsl:if test="cda:participantRole/cda:playingEntity/cda:name/text()">
        <name value="{cda:participantRole/cda:playingEntity/cda:name}" />
      </xsl:if>
      <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:participantRole/cda:telecom" /></xsl:call-template>
      <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:participantRole/cda:addr" /></xsl:call-template>
    </Organization>
  </xsl:template>

  <!-- standard Organization from representedCustodianOrganization, representedOrganization, etc -->
  <xsl:template name="create-organization">
    <!-- MD: Check IG -->
    <!--<xsl:variable name="vCurrentIg">
            <xsl:call-template name="get-current-ig" />
        </xsl:variable>-->

    <Organization>
      <!-- MD: for eICR Organization using us-ph-organization profile -->
      <xsl:choose>
        <xsl:when test="$gvCurrentIg = 'eICR'">
          <meta>
            <profile value="http://hl7.org/fhir/us/ecr/StructureDefinition/us-ph-organization" />
          </meta>
        </xsl:when>
        <xsl:otherwise>
          <!-- SG 20191211: Add meta.profile -->
          <xsl:call-template name="add-participant-meta" />
        </xsl:otherwise>
      </xsl:choose>

      <xsl:variable name="vInheritRoleIds" as="xs:boolean"
        select="not(preceding-sibling::cda:assignedPerson) and not(self::cda:providerOrganization) and not(self::cda:serviceProviderOrganization) and not(self::cda:receivedOrganization and preceding-sibling::cda:informationRecipient) and not(self::cda:scopingOrganization[parent::cda:associatedEntity/@classCode = 'SDLOC'])" />
      <!-- 20261124 Claude (RT-A14): the last test above. The scopingOrganization of an additional
           facility (header LOC participant) is the umbrella organization, so the facility's ids on
           the associatedEntity are not its ids (the RT-C11 rule for serviceProviderOrganization). -->
      <!-- 20261124 Claude (RT-A8): a providerOrganization with no telecom/addr of its own must not
           borrow the patientRole's - that is the patient's phone and home address. It goes straight
           to the data-absent-reason fallback instead. -->
      <xsl:variable name="vInheritRoleContact" as="xs:boolean" select="not(self::cda:providerOrganization)" />
      <xsl:choose>
        <!-- If this is an Organization without a person preceding-sibling 
                     grab any ids that are preceding siblings because otherwise they will get
                     lost - if there was a preceding sibling that was a person the ids
                     would get put into a PractitionerRole 
                     However, can only have one NPI (2.16.840.1.113883.4.6) and one CLIA (2.16.840.1.113883.4.7), 
                     so pick the first non-null NPI and first non-null CLIA and use that -->

        <!-- 20260729 Claude: Refactor - the NPI/CLIA/other identifier selection logic was duplicated verbatim in all
             three branches; now factored into the named template output-org-identifiers below. Behavior unchanged -->
        <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A8): the preceding-sibling ids
             belong to whoever holds the enclosing role, which is not always this organization's own
             role holder. Two cases are now excluded:
             - providerOrganization: its preceding siblings are patientRole/id, i.e. the PATIENT's
               identifiers, which were being emitted as identifiers of the provider organization
               (live in 16 corpus documents);
             - receivedOrganization when the intendedRecipient has a person: that person element is
               named informationRecipient, not assignedPerson, so the test above never saw it and the
               recipient's ids were copied onto the organization as well as the PractitionerRole.
             - 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-C11) serviceProviderOrganization:
               its preceding siblings are healthCareFacility/id, i.e. the FACILITY's identifiers, which
               already go to the Location. Vol 2 (CONF:4527-12/13 vs 4527-16/1147) defines the facility
               and the "umbrella organization under which the facility operates" as different entities.
               Copying the facility id here also DROPPED the organization's own NPI/CLIA when both had
               one (only one of each is kept and the facility's came first).
             Everything else inherits exactly as before. -->
        <xsl:when test="$vInheritRoleIds and cda:id">
          <xsl:call-template name="output-org-identifiers">
            <xsl:with-param name="pIds" select="cda:id | preceding-sibling::cda:id" />
          </xsl:call-template>
        </xsl:when>
        <xsl:when test="$vInheritRoleIds">
          <xsl:call-template name="output-org-identifiers">
            <xsl:with-param name="pIds" select="preceding-sibling::cda:id" />
          </xsl:call-template>
        </xsl:when>
        <xsl:when test="cda:id">
          <xsl:call-template name="output-org-identifiers">
            <xsl:with-param name="pIds" select="cda:id" />
          </xsl:call-template>
        </xsl:when>
      </xsl:choose>
      <xsl:apply-templates select="cda:code">
        <xsl:with-param name="pElementName">type</xsl:with-param>
      </xsl:apply-templates>
      <active value="true" />
      <xsl:for-each select="cda:standardIndustryClassCode">
        <xsl:call-template name="newCreateCodableConcept">
          <xsl:with-param name="pElementName">type</xsl:with-param>
        </xsl:call-template>
      </xsl:for-each>
      <!-- SG: Update to deal with nullFlavor -->
      <xsl:choose>
        <xsl:when test="cda:name/text()">
          <name>
            <xsl:attribute name="value">
              <xsl:value-of select="cda:name" />
            </xsl:attribute>
          </name>
        </xsl:when>
        <xsl:when test="cda:name[@nullFlavor]">
          <name>
            <xsl:apply-templates select="cda:name/@nullFlavor" mode="data-absent-reason-extension" />
          </name>
        </xsl:when>
        <xsl:otherwise>
          <!-- 20260729 Claude: Fix - typo "Orgainzation" in the warning message -->
          <xsl:comment>WARNING: Missing cda:representedOrganization/cda:name in CDA document</xsl:comment>
        </xsl:otherwise>
      </xsl:choose>


      <!-- SG: US Core Organization needs a telecom so if this is a organization that
            doesn't have a telecom, check to see if its containing role has telecom(s) that
            we can use
            in the case of location/serviceProviderOrganization, let's check siblings
             -->
      <xsl:choose>
        <!-- 20261203 Claude (SG decision 2026-12-03): a telecom with neither a value nor a nullFlavor is no
             longer carried (see the cda:telecom template), so the tests below count only usable telecoms;
             otherwise such a telecom would switch off the fallback and leave the resource with none. -->
        <!-- If the organization has a telecom, use it -->
        <xsl:when test="cda:telecom[normalize-space(@value) or @nullFlavor]">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:telecom" /></xsl:call-template>
        </xsl:when>
        <!-- If the parent role has a telcom, use that -->
        <xsl:when test="$vInheritRoleContact and parent::*/cda:telecom[normalize-space(@value) or @nullFlavor]">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="parent::*/cda:telecom" /></xsl:call-template>
        </xsl:when>
        <!-- else if a sibling has a telecom, use that -->
        <xsl:when test="$vInheritRoleContact and preceding-sibling::*/cda:telecom[normalize-space(@value) or @nullFlavor]">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="preceding-sibling::*/cda:telecom" /></xsl:call-template>
        </xsl:when>
        <xsl:when test="$vInheritRoleContact and following-sibling::*/cda:telecom[normalize-space(@value) or @nullFlavor]">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="following-sibling::*/cda:telecom" /></xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
          <telecom>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </telecom>
        </xsl:otherwise>
      </xsl:choose>
      <!-- SG: US Public Health Organization needs an address so if this is a organization that
            doesn't have a address, check to see if its containing role has an address(s) that
            we can use 
            in the case of location/serviceProviderOrganization, let's check siblings
      -->
      <xsl:choose>
        <!-- If the organization has an address, use it -->
        <xsl:when test="cda:addr">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="cda:addr" /></xsl:call-template>
        </xsl:when>
        <!-- else if the parent role has an address, use that -->
        <xsl:when test="$vInheritRoleContact and parent::*/cda:addr">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="parent::*/cda:addr" /></xsl:call-template>
        </xsl:when>
        <!-- else if a sibling has an address, use that -->
        <xsl:when test="$vInheritRoleContact and preceding-sibling::*/cda:addr">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="preceding-sibling::*/cda:addr" /></xsl:call-template>
        </xsl:when>
        <xsl:when test="$vInheritRoleContact and following-sibling::*/cda:addr">
          <xsl:call-template name="organization-contact"><xsl:with-param name="pNodes" select="following-sibling::*/cda:addr" /></xsl:call-template>
        </xsl:when>
        <xsl:otherwise>
          <address>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </address>
        </xsl:otherwise>
      </xsl:choose>
    </Organization>
  </xsl:template>

  <!-- 20260729 Claude: Added - shared identifier output for organizations. An org can only have one NPI
       (2.16.840.1.113883.4.6) and one CLIA (2.16.840.1.113883.4.7): when more than one candidate exists the first one
       with an extension wins; all other identifiers pass through. Replaces three verbatim copies of this logic -->
  <xsl:template name="output-org-identifiers">
    <xsl:param name="pIds" />
    <xsl:variable name="vPossibleNPIOrgIdentifiers" select="$pIds[@root = '2.16.840.1.113883.4.6']" />
    <xsl:variable name="vPossibleCLIAOrgIdentifiers" select="$pIds[@root = '2.16.840.1.113883.4.7']" />
    <xsl:variable name="vPossibleOtherOrgIdentifiers" select="$pIds[not(@root = '2.16.840.1.113883.4.6') and not(@root = '2.16.840.1.113883.4.7')]" />
    <xsl:choose>
      <xsl:when test="count($vPossibleNPIOrgIdentifiers) > 1">
        <xsl:apply-templates select="$vPossibleNPIOrgIdentifiers[@extension][1]" />
      </xsl:when>
      <xsl:otherwise>
        <xsl:apply-templates select="$vPossibleNPIOrgIdentifiers" />
      </xsl:otherwise>
    </xsl:choose>
    <xsl:choose>
      <xsl:when test="count($vPossibleCLIAOrgIdentifiers) > 1">
        <xsl:apply-templates select="$vPossibleCLIAOrgIdentifiers[@extension][1]" />
      </xsl:when>
      <xsl:otherwise>
        <xsl:apply-templates select="$vPossibleCLIAOrgIdentifiers" />
      </xsl:otherwise>
    </xsl:choose>
    <xsl:apply-templates select="$vPossibleOtherOrgIdentifiers" />
  </xsl:template>
  <!-- 20261212 Claude (SG decision 2026-12-12, option 1): telecom and address of an Organization.
       FHIR forbids use 'home' on an organization's address (org-2) and telecom (org-3). A source that sends
       one with a home use (addr use="H", telecom use="HP") is wrong data, but the transform must not write
       invalid FHIR: the telecom or address is written as usual and the use is left out. Nothing is put in
       its place. Every Organization in this file writes its telecom and address through this template. -->
  <xsl:template name="organization-contact">
    <xsl:param name="pNodes" as="node()*" />
    <xsl:variable name="vContact">
      <xsl:apply-templates select="$pNodes" />
    </xsl:variable>
    <xsl:apply-templates select="$vContact/node()" mode="organization-contact" />
  </xsl:template>
  <xsl:template match="fhir:telecom/fhir:use[@value = 'home'] | fhir:address/fhir:use[@value = 'home']" mode="organization-contact" />
  <xsl:template match="@* | node()" mode="organization-contact">
    <xsl:copy>
      <xsl:apply-templates select="@* | node()" mode="organization-contact" />
    </xsl:copy>
  </xsl:template>
</xsl:stylesheet>
