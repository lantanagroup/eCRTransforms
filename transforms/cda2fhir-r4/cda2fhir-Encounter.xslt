<?xml version="1.0" encoding="UTF-8"?>
<xsl:stylesheet xmlns="http://hl7.org/fhir" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:cda="urn:hl7-org:v3" xmlns:fhir="http://hl7.org/fhir" xmlns:sdtc="urn:hl7-org:sdtc"
  xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:lcg="http://www.lantanagroup.com"
  exclude-result-prefixes="lcg xsl cda fhir xs xsi sdtc xhtml" version="2.0">

  <!-- 20261124 Claude (SG decisions 2026-11-24, re-trace finding RT-C10): the performers of the body
       Encounter Activities (22.4.49) that the eICR document Encounter lists as participants.
       In real eICRs the activity performer is usually the attending already named in the header, and
       the same performer is repeated on every activity, so they are de-duplicated: a performer is left
       out when the header responsibleParty or an encounterParticipant, or an earlier activity
       performer, has the same first id (the same id is the same person or organization), or with no id at all the
       same person name, or with no person the same organization name (lcg:performer-key).
       Used by the activity's bundle-entry template (which creates the resources) and by the participant
       loop in the Encounter body (which references them), so the two always agree. -->
  <xsl:function name="lcg:performer-key" as="xs:string">
    <xsl:param name="pAssignedEntity" as="element()?" />
    <xsl:variable name="vId" select="($pAssignedEntity/cda:id[not(@nullFlavor)])[1]" />
    <xsl:sequence
      select="if ($vId) then concat('id|', $vId/@root, '|', $vId/@extension)
              else if ($pAssignedEntity/cda:assignedPerson) then concat('person|', normalize-space(string-join($pAssignedEntity/cda:assignedPerson/cda:name//text(), ' ')))
              else concat('org|', normalize-space($pAssignedEntity/cda:representedOrganization/cda:name[1]))" />
  </xsl:function>
  <xsl:function name="lcg:eicr-activity-performers" as="element()*">
    <xsl:param name="pDocument" as="document-node()" />
    <xsl:variable name="vEncounter" select="$pDocument/cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter[not(@nullFlavor)]" />
    <xsl:variable name="vHeaderKeys"
      select="for $e in ($vEncounter/cda:responsibleParty[not(@nullFlavor)]/cda:assignedEntity, $vEncounter/cda:encounterParticipant[not(@nullFlavor)]/cda:assignedEntity) return lcg:performer-key($e)" />
    <xsl:variable name="vAll"
      select="if ($vEncounter) then $pDocument//cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/cda:performer[cda:assignedEntity[cda:*[not(@nullFlavor)]]] else ()" />
    <xsl:sequence
      select="$vAll[not(lcg:performer-key(cda:assignedEntity) = $vHeaderKeys)][not(lcg:performer-key(cda:assignedEntity) = (for $p in preceding::cda:performer[parent::cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']] return lcg:performer-key($p/cda:assignedEntity)))]" />
  </xsl:function>

  <xsl:template match="cda:encompassingEncounter" mode="bundle-entry">
    <xsl:call-template name="create-bundle-entry" />

    <xsl:apply-templates select="cda:responsibleParty[not(@nullFlavor)]/cda:assignedEntity[not(@nullFlavor)]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:dataEnterer" mode="bundle-entry" />
    <xsl:apply-templates select="cda:encounterParticipant" mode="bundle-entry" />
    <!-- 20260729 Claude: Fix - the Encounter body emits a participant/individual reference for each author (see the
         author for-each below), but no bundle entry was ever created for them, leaving dangling references -->
    <xsl:apply-templates select="cda:author" mode="bundle-entry" />
    <!-- 20260825 Claude (B15b): companion org-only PractitionerRole for every participation the
         Encounter body classifies as org-direct/org-routed (see the participant loops in the convert
         template and org-practitionerrole-entry in cda2fhir-PractitionerRole.xslt) - the reference
         side and the creation side must stay paired. The mode emits nothing for other kinds. -->
    <xsl:apply-templates select="cda:responsibleParty[not(@nullFlavor)] | cda:encounterParticipant[not(@nullFlavor)] | cda:performer[not(@nullFlavor)] | cda:author" mode="org-practitionerrole-entry" />
    <xsl:apply-templates select="cda:location[not(@nullFlavor)]" mode="bundle-entry" />
    <xsl:apply-templates select="cda:location/cda:healthCareFacility/cda:serviceProviderOrganization[not(@nullFlavor)]" mode="bundle-entry" />

    <!-- Provenance -->
    <xsl:apply-templates select="cda:dataEnterer" mode="provenance" />
    <xsl:apply-templates select="cda:encounterParticipant" mode="provenance" />
  </xsl:template>

  <!-- 20260730 Claude: 4.40 removed from this match and the body match below - Planned Encounter now has
       dedicated templates (see below, per SG's mapping decision). This shared pair keeps 4.49 semantics. -->
  <xsl:template match="cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']" mode="bundle-entry">
    <!-- Don't want a second encounter if this is eICR -->
    <xsl:if test="$gvCurrentIg != 'eICR'">
      <xsl:call-template name="create-bundle-entry" />
      <xsl:apply-templates select="cda:performer" mode="bundle-entry" />
      <!-- 20260825 Claude (B15b): the shared Encounter body also emits participants for this
           activity's performers and (now classified) authors - create their resources and, for
           org-direct/org-routed participations, the companion org-only PractitionerRole the
           participant references (authors previously got NO bundle entry here at all, so a 4.49
           author's participant reference dangled outside eICR). -->
      <xsl:apply-templates select="cda:author" mode="bundle-entry" />
      <xsl:apply-templates select="cda:performer[not(@nullFlavor)] | cda:author" mode="org-practitionerrole-entry" />
    </xsl:if>
    <!-- 20261124 Claude (SG decisions 2026-11-24, re-trace finding RT-C10): in an eICR the activity is
         folded into the one Encounter built from encompassingEncounter, and its performers and
         authors used to be dropped. Now:
         - each performer gets its resources here and is listed as an Encounter.participant (the
           performer loop in the Encounter body below);
         - each author gets its resources and a Provenance whose target is that Encounter.
         Nothing is done when the document has no usable encompassingEncounter (no Encounter exists). -->
    <xsl:variable name="vDocumentEncounter" select="/cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter[not(@nullFlavor)]" />
    <xsl:if test="$gvCurrentIg = 'eICR' and $vDocumentEncounter">
      <xsl:apply-templates select="cda:performer intersect lcg:eicr-activity-performers(/)" mode="bundle-entry" />
      <xsl:apply-templates select="cda:performer intersect lcg:eicr-activity-performers(/)" mode="org-practitionerrole-entry" />
      <xsl:for-each select="cda:author[cda:*[cda:*[not(@nullFlavor)]]]">
        <xsl:apply-templates select="." mode="bundle-entry" />
        <xsl:apply-templates select="." mode="provenance">
          <xsl:with-param name="pTargetUUID" select="$vDocumentEncounter[1]/@lcg:uuid" />
        </xsl:apply-templates>
      </xsl:for-each>
    </xsl:if>
    <!-- Encounter Diagnosis/Problem Observation -->
    <!-- 20260730 Claude: was a single-level path (entryRelationship/act[4.80]/entryRelationship/observation[4.4]),
         but Encounter Diagnosis acts can NEST (act[4.80]/entryRelationship/act[4.80]/...), and the diagnosis
         REFERENCE side walks //cda:act[4.80] document-deep - so a nested diagnosis observation was referenced but
         its Condition never created (dangling Encounter.diagnosis.condition; found on the 2026-04 Pertussis
         eICRs). Applying bundle-entry to the 4.80 act itself hands descent to the wrapper-unwrap template in
         c-to-fhir-utility.xslt, which recurses through entryRelationship children and reaches every depth. -->
    <xsl:apply-templates
      select="cda:entryRelationship/cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80']"
      mode="bundle-entry" />
  </xsl:template>

  <!-- 20260730 Claude: reference-mode counterpart of the eICR skip in the bundle-entry template above. For eICR
       no resource is created for a 4.49 Encounter Activity (the document's Encounter comes from
       encompassingEncounter, and the Encounters section is skipped wholesale), but Composition's section-entry
       hoisting would still emit a reference wherever one appears outside that section - leaving a dangling
       entry. Suppressing the reference here keeps the emit-reference / create-resource pair in step at a single
       point. 4.40 Planned Encounter is deliberately NOT listed: per SG's mapping decision (2026-07-30) it now
       produces an Encounter with status=planned in every IG - see the dedicated templates below. -->
  <xsl:template match="cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']" mode="reference">
    <xsl:param name="wrapping-elements" />
    <xsl:param name="pElementName">reference</xsl:param>
    <xsl:if test="$gvCurrentIg != 'eICR'">
      <xsl:next-match>
        <xsl:with-param name="wrapping-elements" select="$wrapping-elements" />
        <xsl:with-param name="pElementName" select="$pElementName" />
      </xsl:next-match>
    </xsl:if>
  </xsl:template>

  <!-- 20260730 Claude: Planned Encounter (4.40) -> Encounter with status=planned, per SG's mapping decision.
       Rationale (researched against FHIR R4, C-CDA, and the eCR IG):
       - FHIR draws the boundary at booking-vs-care: Appointment models the scheduling process; "Encounter
         instances may exist before the actual encounter takes place to convey pre-admission information" with
         status=planned. C-CDA 4.40's moodCode value set is INT/ARQ/APT/PRMS/PRP - eCR content carries INT
         (intent), which is planned-Encounter semantics, not a booking. APT/ARQ documents could justify an
         Appointment mapping later; none exist in the corpus.
       - Neither the eCR IG nor US Core profiles Appointment; fhir2cda already derives 4.40 FROM Encounter
         resources, so this keeps the round trip symmetric.
       - No meta.profile is claimed: eicr-encounter/us-ph-encounter describe THE eICR encounter (the
         encompassingEncounter's), not a future planned visit. The eicr-document-bundle entry slicing is open.
       These templates take priority over the shared 4.49|4.40 ones and produce a lean planned Encounter for
       every IG (previously: none for eICR - the reference dangled until suppressed earlier today - and a
       misshapen "current encounter"-style resource for other IGs).
       NOT mapped (deliberately, to avoid re-creating the dangling-reference class): the SDLOC location
       participant (no Location resource is created for a bare participantRole here) - candidate for a future
       Encounter.location mapping if the Location side is wired up first. -->
  <xsl:template match="cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.40']" mode="bundle-entry" priority="1">
    <xsl:call-template name="create-bundle-entry" />
    <xsl:apply-templates select="cda:performer" mode="bundle-entry" />
    <!-- Planned encounters can still carry Encounter Diagnosis wrappers; unwrap recursively as for 4.49 -->
    <xsl:apply-templates
      select="cda:entryRelationship/cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80']"
      mode="bundle-entry" />
  </xsl:template>

  <xsl:template match="cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.40']" priority="1">
    <Encounter>
      <xsl:comment>Planned Encounter</xsl:comment>
      <xsl:apply-templates select="cda:id" />
      <!-- moodCode INT/PRMS/PRP/ARQ/APT all describe an encounter that has not started -->
      <status value="planned" />
      <xsl:choose>
        <!-- ActCode / ActEncounterCode codes are class; anything else (e.g. SNOMED) is type, class falls back -->
        <xsl:when test="cda:code[@codeSystem = '2.16.840.1.113883.5.4'] or cda:code[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <!-- 20260804 Claude (CDAFHIR-016 residual): this value path was missed by the 20260804 sweep,
                 which only covered the encompassingEncounter choose below. It selected cda:code/@code with
                 neither the codeSystem filter its own when-test uses nor the (...)[1] positional guard its
                 sibling translation path already has - the exact space-joining shape 016 set out to
                 eliminate. cda:encounter/code is 1..1 in C-CDA so no corpus document trips it today; fixed
                 for shape, and expected to be a no-op on every snapshot. -->
            <code value="{(cda:code[@codeSystem = ('2.16.840.1.113883.5.4', '2.16.840.1.113883.1.11.13955')])[1]/@code}" />
          </class>
        </xsl:when>
        <xsl:when test="cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.5.4'] or cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{cda:code/cda:translation[@codeSystem = ('2.16.840.1.113883.5.4', '2.16.840.1.113883.1.11.13955')][1]/@code}" />
          </class>
        </xsl:when>
        <xsl:otherwise>
          <!-- 20260804 Claude (CDAFHIR-051): was a v3-NullFlavor NI coding. Encounter.class is 1..1 with a
               REQUIRED binding to ActEncounterCode, and a required binding admits no code outside the value
               set - so NI was a hard conformance failure, not a null (and class is a plain Coding, so there
               is no CodeableConcept.text escape hatch either). Live on the Planned Encounter of a COVID
               corpus document whose 4.40 code is SNOMED 270427003: the SNOMED code is correctly routed to
               Encounter.type just below, so class genuinely has no source. Emitting the data-absent-reason
               extension instead, per the convention used for Location.name (item 42). DAR code "unknown"
               matches what c-to-fhir-utility maps NI to, so the intended semantics are preserved. -->
          <class>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </class>
        </xsl:otherwise>
      </xsl:choose>
      <xsl:for-each select="cda:code[not(@codeSystem = ('2.16.840.1.113883.5.4', '2.16.840.1.113883.1.11.13955'))]">
        <xsl:call-template name="newCreateCodableConcept">
          <xsl:with-param name="pElementName" select="'type'" />
          <xsl:with-param name="pIncludeCoding" select="true()" />
          <xsl:with-param name="includeTranslations" select="true()" />
        </xsl:call-template>
      </xsl:for-each>
      <xsl:call-template name="subject-reference" />
      <xsl:if test="cda:effectiveTime[@value | cda:low/@value]">
        <period>
          <xsl:choose>
            <xsl:when test="cda:effectiveTime/@value">
              <start value="{lcg:cdaTS2date(cda:effectiveTime/@value)}" />
            </xsl:when>
            <xsl:otherwise>
              <start value="{lcg:cdaTS2date(cda:effectiveTime/cda:low/@value)}" />
              <xsl:if test="cda:effectiveTime/cda:high/@value">
                <end value="{lcg:cdaTS2date(cda:effectiveTime/cda:high/@value)}" />
              </xsl:if>
            </xsl:otherwise>
          </xsl:choose>
        </period>
      </xsl:if>
      <xsl:for-each select="cda:entryRelationship/cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80']">
        <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.4']">
          <diagnosis>
            <condition>
              <xsl:apply-templates select="." mode="reference" />
            </condition>
            <xsl:call-template name="encounter-diagnosis-rank" />
          </diagnosis>
        </xsl:for-each>
      </xsl:for-each>
    </Encounter>
  </xsl:template>

  <xsl:template
    match="cda:encompassingEncounter[not(@nullFlavor)] | cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']">
    <Encounter>
      <xsl:choose>
        <xsl:when test="$gvCurrentIg = 'eICR'">
          <xsl:call-template name="add-participant-meta" />
          <!-- For eICR we need to grab the Encounter section text -->
          <!-- 20261203 Claude (SG decision 2026-12-03): the narrative is written only when the Encounters section
               has text (Encounter.text is optional); the fixed paragraph "..." that used to follow it is gone. -->
          <xsl:if test="//cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.22.1']/cda:text[normalize-space(.) or *]">
            <text>
              <xsl:choose>
                <xsl:when
                  test="count(//cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.22.1']/cda:entry) = count(//cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.22.1']/cda:entry[@typeCode = 'DRIV'])">
                  <status value="generated" />
                </xsl:when>
                <xsl:otherwise>
                  <status value="additional" />
                </xsl:otherwise>
              </xsl:choose>
              <div xmlns="http://www.w3.org/1999/xhtml">
                <xsl:apply-templates select="//cda:section[cda:templateId/@root = '2.16.840.1.113883.10.20.22.2.22.1']/cda:text" />
              </div>
            </text>
          </xsl:if>
        </xsl:when>
        <xsl:otherwise>
          <!-- set meta profile based on Ig -->
          <xsl:choose>
            <xsl:when test="$gvCurrentIg = 'NA'">
              <xsl:call-template name="add-meta" />
            </xsl:when>
            <xsl:otherwise>
              <xsl:variable name="vProfileValue">
                <xsl:call-template name="get-profile-for-ig">
                  <xsl:with-param name="pIg" select="$gvCurrentIg" />
                  <xsl:with-param name="pResource" select="'Encounter'" />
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

        </xsl:otherwise>
      </xsl:choose>

      <!-- SG 20260629: Removing code that limits this to one encounter id
           2026 version of eICR Encounter has been updated to allow multiple identifiers
           eICR Validation will fail if using an earlier version -->
      <!-- Note, there are also ids on the other Encounters.
        If this is eCR get the id from other encounters in the CDA-->
      <!-- 20260824 Claude (per SG): the encompassingEncounter and the Encounter Activity (4.49) /
           Encounter Diagnosis act (4.80) routinely carry the SAME id (seen live in the TN eICR:
           root 2.16.840.1.113883.19.1614.88 / extension 9044494381677, once bare and once with
           assigningAuthorityName EPIC), which emitted two DUPLICATE identifiers. Identifiers are
           duplicates when their mapped (system, value) match - i.e. same @root (case-blind; uuid
           roots are lowercased by the id template) and same @extension (case-SENSITIVE, item 002).
           One identifier is emitted per unique pair. The assigner does not distinguish duplicates,
           but survives the merge: within a group, the first id that carries an
           assigningAuthorityName is the one transformed (so its assigner is kept; when several
           disagree, the first wins - SG's rule); with no assigner anywhere, the first id wins.
           TRULY distinct identifiers still all emit: the profile's max-1 error on those is
           tolerated until the balloting IG version (which allows multiples) lands. -->
      <xsl:comment select="'INFO: Ids from encompassingEncounter + Encounter Activity / Encounter Diagnosis acts, deduplicated by (system, value)'" />
      <xsl:variable name="vBodyEncounterIds"
        select="(//cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49'] | //cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80'])/cda:id" />
      <xsl:variable name="vEncounterIds" select="cda:id | $vBodyEncounterIds[$gvCurrentIg = 'eICR']" />
      <xsl:for-each-group select="$vEncounterIds" group-by="concat(lower-case(@root), '||', @extension)">
        <xsl:apply-templates select="(current-group()[@assigningAuthorityName][1], .)[1]" />
      </xsl:for-each-group>

      <xsl:if test="local-name(.) eq 'encounter'">
        <xsl:choose>
          <xsl:when test="@moodCode = 'EVN'">
            <status value="finished" />
          </xsl:when>
          <xsl:when test="@moodCode = 'INT' or @moodCode = 'RQO'">
            <status value="planned" />
          </xsl:when>
          <xsl:otherwise>
            <status value="unknown" />
          </xsl:otherwise>
        </xsl:choose>
      </xsl:if>

      <!-- Added to deal with status of encompassingEncounter -->
      <xsl:if test="local-name(.) eq 'encompassingEncounter'">
        <!-- Use times to find out the status of the encounter -->
        <xsl:choose>
          <xsl:when test="not(cda:effectiveTime)">
            <status value="unknown" />
          </xsl:when>
          <!-- 20261124 Claude (SG decision 2026-11-24): the external encounter case. eICR Volume 2:
               where a trigger occurs outside of an encounter the document carries
               encompassingEncounter/code PHC2237 (External Encounter) with id and
               effectiveTime/low null-flavored NA, and the provider and facility are carried by
               ClinicalDocument/author. effectiveTime is still present (it is 1..1), so this used
               to fall through to "in-progress" - asserting an encounter under way when the source
               says there is none. Status is "unknown" for PHC2237 whatever the times say; tested
               before the high/@value rule so that holds. Matched on @code alone, like PHC1464. -->
          <xsl:when test="cda:code/@code = 'PHC2237'">
            <status value="unknown" />
          </xsl:when>
          <!-- 20260803 Claude (item 44/CDAFHIR-017): was cda:effectiveTime/cda:high (existence) -
               a <high nullFlavor="UNK"/> means the end is UNKNOWN, not that the encounter finished.
               Now requires an actual @value; the nullFlavor case falls through to in-progress. -->
          <xsl:when test="cda:effectiveTime/cda:high/@value">
            <status value="finished" />
          </xsl:when>
          <xsl:otherwise>
            <status value="in-progress" />
          </xsl:otherwise>
        </xsl:choose>
      </xsl:if>

      <!-- RG: If any code or translation is from the ActCode code system, use that to populate class, otherwise make it a nullFlavor -->
      <!-- 20260803 Claude (CDAFHIR-016): three repairs to this choose, behavior preserved for the
           single-encounter documents that dominate the corpus:
           1. Encounter.class is 1..1 - every value path is now wrapped (...)[1]. The old paths selected
              EVERY matching code and the attribute value template space-joined them into one invalid
              code when a document carried several Encounter Activities.
           2. The translation value paths now carry the same codeSystem filter as their tests - the old
              paths took every translation, so a code with a second non-ActCode translation joined both.
           3. The document-wide Encounter Activity fallbacks are now gated on eICR. In eICR the 4.49
              activities are deduplicated INTO this encounter (the 2026-07-30 mapping decision, same
              model as SG's 20260629 identifier merge), so borrowing their class is intentional there.
              In any other document type the 4.49s are separate Encounter resources, and borrowing one
              encounter's class for another was a data leak. -->
      <xsl:choose>
        <!-- 20261130 Claude (SG decision 2026-11-30): the external encounter case. The eCR FHIR IG says, on the
             eICR Composition profile page: "Where a trigger occurs outside of an encounter and Encounter.class
             is set to PHC2237, system=2.16.840.1.114222.4.5.274 (External Encounter) ...". So class carries
             PHC2237 itself. It used to fall to the otherwise branch below and get a data-absent-reason of
             "unknown". The comment there calls the class binding REQUIRED; that was wrong. It is extensible
             in base R4, us-core-encounter and eicr-encounter, so a code outside ActEncounterCode is allowed
             when none of its concepts applies, which is exactly this case. Tested first, so an
             ActEncounterCode elsewhere in the document does not replace it. PHC2237 is also still written
             to Encounter.type by the loop after this choose. -->
        <xsl:when test="cda:code[@code = 'PHC2237'][@codeSystem = '2.16.840.1.114222.4.5.274']">
          <class>
            <system value="urn:oid:2.16.840.1.114222.4.5.274" />
            <code value="PHC2237" />
            <display value="External Encounter" />
          </class>
        </xsl:when>
        <xsl:when test="cda:code[@codeSystem = '2.16.840.1.113883.5.4']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(cda:code[@codeSystem = '2.16.840.1.113883.5.4'])[1]/@code}" />
          </class>
        </xsl:when>
        <xsl:when test="cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.5.4']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.5.4'])[1]/@code}" />
          </class>
        </xsl:when>
        <!-- also check encounter -->
        <xsl:when test="$gvCurrentIg = 'eICR' and //cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/cda:code[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(//cda:encounter[cda:templateId/@root='2.16.840.1.113883.10.20.22.4.49']/cda:code[@codeSystem = '2.16.840.1.113883.1.11.13955'])[1]/@code}" />
          </class>
        </xsl:when>
        <xsl:when test="$gvCurrentIg = 'eICR' and //cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.5.4']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(//cda:encounter[cda:templateId/@root='2.16.840.1.113883.10.20.22.4.49']/cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.5.4'])[1]/@code}" />
          </class>
        </xsl:when>
        <!-- MD: add for ambulatory encounter-->
        <xsl:when test="cda:code[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(cda:code[@codeSystem = '2.16.840.1.113883.1.11.13955'])[1]/@code}" />
          </class>
        </xsl:when>
        <xsl:when test="cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.1.11.13955'])[1]/@code}" />
          </class>
        </xsl:when>
        <!-- Also check encounter -->
        <xsl:when test="$gvCurrentIg = 'eICR' and //cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.1.11.13955']">
          <class>
            <system value="http://terminology.hl7.org/CodeSystem/v3-ActCode" />
            <code value="{(//cda:encounter[cda:templateId/@root='2.16.840.1.113883.10.20.22.4.49']/cda:code/cda:translation[@codeSystem = '2.16.840.1.113883.1.11.13955'])[1]/@code}" />
          </class>
        </xsl:when>
        <xsl:otherwise>
          <!-- 20260804 Claude (CDAFHIR-051): was a v3-NullFlavor NI coding (the 20260729 note below fixed
               the display spelling but left the underlying violation). Encounter.class is 1..1 with a
               REQUIRED binding to ActEncounterCode, so NI was a conformance failure rather than a null.
               [20261130 correction: the binding is extensible, not required, and PHC2237 no longer lands
               here; see the first branch of this choose. This branch now serves only codes that are neither
               an ActEncounterCode nor PHC2237.]
               Live on the eICR External Encounter shape: encompassingEncounter/code PHC2237 is a PHIN VS
               local code with no translations and no ActEncounterCode anywhere in the document - the
               absence of a class is the entire point of an External Encounter, so every document using
               PHC2237 lands here. Data-absent-reason instead, per the Location.name convention (item 42);
               "unknown" is what c-to-fhir-utility already maps NI to. ("not-applicable" is arguably
               better for PHC2237 specifically, but distinguishing it would mean special-casing that code
               and "unknown" is defensible for both paths - noted as an open question, not a residual.) -->
          <class>
            <extension url="http://hl7.org/fhir/StructureDefinition/data-absent-reason">
              <valueCode value="unknown" />
            </extension>
          </class>
        </xsl:otherwise>
      </xsl:choose>

      <xsl:for-each select="cda:code[not(@codeSystem = '2.16.840.1.113883.1.11.13955')]">
        <xsl:call-template name="newCreateCodableConcept">
          <xsl:with-param name="pElementName" select="'type'" />
          <xsl:with-param name="pIncludeCoding" select="true()" />
          <xsl:with-param name="includeTranslations" select="true()" />
        </xsl:call-template>
      </xsl:for-each>

      <!-- Also get any encounter codes -->
      <!-- 20260803 Claude (CDAFHIR-016): gated on eICR - there the 4.49 activities ARE this encounter
           (dedup model, same as the identifier merge above), so absorbing their codes as type is
           intentional. In other document types the 4.49s are separate resources and this leaked one
           encounter's codes into another. Encounter.type is 0..*, so the multi-activity merge stays. -->
      <xsl:for-each select="//cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49'][$gvCurrentIg = 'eICR']/cda:code[not(@codeSystem = '2.16.840.1.113883.1.11.13955')]">
        <xsl:call-template name="newCreateCodableConcept">
          <xsl:with-param name="pElementName" select="'type'" />
          <xsl:with-param name="pIncludeCoding" select="true()" />
          <xsl:with-param name="includeTranslations" select="true()" />
        </xsl:call-template>
      </xsl:for-each>

      <xsl:call-template name="subject-reference" />

      <!-- 20260825 Claude (B15b): Encounter.participant.individual only allows
           Practitioner|PractitionerRole|RelatedPerson (eicr-encounter 2.1.2 = us-ph-encounter 2.1.2;
           us-core-encounter 3.1.1 is even tighter: us-core-practitioner only) - never Patient,
           Organization, or Device. Each participation is therefore CLASSIFIED first
           (lcg:participation-target-kind):
           - person / other: unchanged emission (the role-uuid reference, as before)
           - org-direct / org-routed: individual references the companion org-only PractitionerRole
             (created by the owning bundle-entry template, mode org-practitionerrole-entry)
           - device or patient-routed: the WHOLE participant element is suppressed - individual would
             be omitted and an empty participant violates ele-1 -->
      <xsl:for-each select="cda:responsibleParty[not(@nullFlavor)]">
        <xsl:variable name="vKind" select="lcg:participation-target-kind(.)" />
        <xsl:if test="not($vKind = ('device', 'patient'))">
          <participant>
            <type>
              <coding>
                <system value="http://terminology.hl7.org/CodeSystem/v3-ParticipationType" />
                <code value="ATND" />
              </coding>
            </type>
            <!--<xsl:apply-templates select="cda:assignedEntity/cda:code">
                        <xsl:with-param name="pElementName">type</xsl:with-param>
                    </xsl:apply-templates>-->
            <xsl:choose>
              <xsl:when test="$vKind = ('org-direct', 'org-routed')">
                <xsl:apply-templates select="." mode="rename-reference-participant">
                  <xsl:with-param name="pElementName">individual</xsl:with-param>
                  <xsl:with-param name="pPersonOnlyTargets" select="true()" />
                </xsl:apply-templates>
              </xsl:when>
              <xsl:otherwise>
                <individual>
                  <xsl:apply-templates select="cda:assignedEntity" mode="reference" />
                </individual>
              </xsl:otherwise>
            </xsl:choose>
          </participant>
        </xsl:if>
      </xsl:for-each>
      <!-- 20261124 Claude (RT-C10): for the eICR document Encounter, also the performers of the body
           Encounter Activities (22.4.49), whose resources are created by the activity's bundle-entry
           template above. -->
      <xsl:for-each
        select="cda:encounterParticipant[not(@nullFlavor)] | cda:performer[not(@nullFlavor)] | (if (self::cda:encompassingEncounter and $gvCurrentIg = 'eICR') then lcg:eicr-activity-performers(/) else ())">
        <xsl:variable name="vKind" select="lcg:participation-target-kind(.)" />
        <xsl:if test="not($vKind = ('device', 'patient'))">
          <participant>
            <!--<type>
                        <coding>
                            <system value="http://terminology.hl7.org/CodeSystem/v3-ParticipationType" />
                            <code value="PPRF" />
                        </coding>
                    </type>-->

            <!--<xsl:apply-templates select="cda:assignedEntity/cda:code">
                        <xsl:with-param name="pElementName">type</xsl:with-param>
                    </xsl:apply-templates>-->
            <xsl:choose>
              <xsl:when test="$vKind = ('org-direct', 'org-routed')">
                <xsl:apply-templates select="." mode="rename-reference-participant">
                  <xsl:with-param name="pElementName">individual</xsl:with-param>
                  <xsl:with-param name="pPersonOnlyTargets" select="true()" />
                </xsl:apply-templates>
              </xsl:when>
              <xsl:otherwise>
                <individual>
                  <xsl:apply-templates select="cda:assignedEntity" mode="reference" />
                </individual>
              </xsl:otherwise>
            </xsl:choose>
          </participant>
        </xsl:if>
      </xsl:for-each>

      <!--<xsl:choose>
                
                <xsl:when test="
                        cda:author/cda:assignedAuthor/cda:assignedPerson or
                        ancestor::cda:section[1]/cda:author[1]/cda:assignedAuthor or
                        /cda:ClinicalDocument/cda:author[1]/cda:assignedAuthor/cda:assignedPerson or
                        /cda:ClinicalDocument/cda:componentOf/cda:encompassingEncounter/cda:responsibleParty">-->
      <!-- 20260729 Claude: Fix - cda:assignedPerson was applied in mode="rename-reference-participant", which has no
           matching template (it matches cda:author | cda:performer), so XSLT built-in rules copied the person's name
           text into the output instead of emitting a reference. Now the author itself is applied in that mode, which
           resolves to the assignedAuthor's uuid (the PractitionerRole resource) -->
      <!-- 20260825 Claude (B15b): select widened from cda:author[cda:assignedAuthor/cda:assignedPerson]
           to a classification: 'person' emits exactly as before; org-direct/org-routed authors (live
           latent: the person-less org author on the 4.49 Encounter Activity in the TN eICR) now emit a
           participant whose individual references the companion org-only PractitionerRole; device,
           patient-routed and 'other' (hollow-unmatched - previously not emitted either) produce NO
           participant at all (empty participant violates ele-1; Patient/Device are not legal
           individual targets). -->
      <xsl:for-each select="cda:author[lcg:participation-target-kind(.) = ('person', 'org-direct', 'org-routed')]">
        <participant>
          <xsl:apply-templates select="." mode="rename-reference-participant">
            <xsl:with-param name="pElementName">individual</xsl:with-param>
            <xsl:with-param name="pPersonOnlyTargets" select="true()" />
          </xsl:apply-templates>
        </participant>
      </xsl:for-each>
      <!--</xsl:when>
            </xsl:choose>-->
      <!-- 20261124 Claude (SG decision 2026-11-24, re-trace finding RT-A13): reference the participant,
           not its associatedEntity. The RelatedPerson entry is created at the participant's uuid
           (cda2fhir-RelatedPerson.xslt), so the associatedEntity uuid resolved to nothing. -->
      <xsl:for-each select="/cda:ClinicalDocument/cda:participant[cda:associatedEntity[@classCode = 'NOK']]">
        <participant>
          <individual>
            <xsl:apply-templates select="." mode="reference" />
          </individual>
        </participant>
      </xsl:for-each>
      <!-- 20261211 Claude (SG decision 2026-12-11, option 1): the other header participants of type IND that
           are people (cda2fhir-RelatedPerson.xslt). A RelatedPerson entry sits at the participant's uuid, a
           PractitionerRole entry (classCode PROV or ASSIGNED) at its associatedEntity's. Nothing referenced
           either, so both were orphan entries. -->
      <xsl:for-each select="/cda:ClinicalDocument/cda:participant[lcg:isHeaderPersonParticipant(.)]">
        <participant>
          <individual>
            <xsl:choose>
              <xsl:when test="lcg:isHeaderRelatedPersonParticipant(.)">
                <xsl:apply-templates select="." mode="reference" />
              </xsl:when>
              <xsl:otherwise>
                <xsl:apply-templates select="cda:associatedEntity" mode="reference" />
              </xsl:otherwise>
            </xsl:choose>
          </individual>
        </participant>
      </xsl:for-each>
      <xsl:apply-templates select="cda:effectiveTime" mode="period" />
      <xsl:choose>
        <xsl:when test="local-name(.) = 'encompassingEncounter'">
          <xsl:apply-templates select="/cda:ClinicalDocument/cda:documentationOf/cda:serviceEvent/cda:code">
            <xsl:with-param name="pElementName">reasonCode</xsl:with-param>
          </xsl:apply-templates>
        </xsl:when>
        <xsl:otherwise>
          <xsl:for-each select="cda:entryRelationship[@typeCode = 'RSON']/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.19']">
            <xsl:apply-templates select="cda:value[@xsi:type = 'CD']">
              <xsl:with-param name="pElementName">reasonCode</xsl:with-param>
            </xsl:apply-templates>
          </xsl:for-each>
        </xsl:otherwise>
      </xsl:choose>
      <xsl:choose>
        <!-- When this is an eICR and we are inside the encompassingEncounter we want to put the encounter diagnoses in this encounter -->
        <xsl:when test="local-name(.) = 'encompassingEncounter' and $gvCurrentIg = 'eICR'">
          <xsl:for-each select="//cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80']">
            <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.4']">
              <diagnosis>
                <xsl:apply-templates select="self::node()" mode="entry-extension" />
                <condition>
                  <xsl:apply-templates select="." mode="reference" />
                </condition>
                <xsl:call-template name="encounter-diagnosis-rank" />
              </diagnosis>
            </xsl:for-each>
          </xsl:for-each>
        </xsl:when>
        <xsl:when test="local-name(.) = 'encompassingEncounter'">
          <xsl:for-each select="//cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80'][not(ancestor::cda:encounter)]">
            <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.4']">
              <diagnosis>
                <condition>
                  <xsl:apply-templates select="." mode="reference" />
                </condition>
                <xsl:call-template name="encounter-diagnosis-rank" />
              </diagnosis>
            </xsl:for-each>
          </xsl:for-each>
        </xsl:when>
        <xsl:otherwise>
          <xsl:for-each select="cda:entryRelationship/cda:act[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.80']">
            <xsl:for-each select="cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.4']">
              <diagnosis>
                <condition>
                  <xsl:apply-templates select="." mode="reference" />
                </condition>
                <xsl:call-template name="encounter-diagnosis-rank" />
              </diagnosis>
            </xsl:for-each>
          </xsl:for-each>
        </xsl:otherwise>
      </xsl:choose>

      <!-- Can only have one dischargeDisposition use the one in the encompassingEncounter first,
                 otherwise use the body encounter one-->
      <xsl:choose>
        <xsl:when test="cda:dischargeDispositionCode">
          <hospitalization>
            <xsl:apply-templates select="cda:dischargeDispositionCode">
              <xsl:with-param name="pElementName" select="'dischargeDisposition'" />
              <xsl:with-param name="pIncludeCoding" select="true()" />
            </xsl:apply-templates>
          </hospitalization>
        </xsl:when>
        <!-- 20260803 Claude (CDAFHIR-016): gated on eICR (dedup model - see class above) and limited
             to the first activity's code: dischargeDisposition is 0..1, so applying templates to every
             activity's sdtc code emitted repeated elements on multi-activity documents. -->
        <xsl:when test="$gvCurrentIg = 'eICR' and //cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/sdtc:dischargeDispositionCode">
          <hospitalization>
            <xsl:apply-templates select="(//cda:encounter[cda:templateId/@root = '2.16.840.1.113883.10.20.22.4.49']/sdtc:dischargeDispositionCode)[1]">
              <xsl:with-param name="pElementName" select="'dischargeDisposition'" />
              <xsl:with-param name="pIncludeCoding" select="true()" />
            </xsl:apply-templates>
          </hospitalization>
        </xsl:when>
      </xsl:choose>


      <!--<sdtc:dischargeDispositionCode code="1" codeSystem="1.2.840.114350.1.13.671.3.7.4.698084.18888" codeSystemName="EPC" displayName="DISCHARGED TO HOME OR SELF CARE (ROUTINE DISCHARGE)">
                    <originalText>DISCHARGED TO HOME OR SELF CARE (ROUTINE DISCHARGE)</originalText>
                </sdtc:dischargeDispositionCode>-->

      <xsl:if test="cda:location[not(@nullFlavor)]">
        <location>
          <location>
            <reference value="urn:uuid:{cda:location/@lcg:uuid}" />
          </location>
        </location>
      </xsl:if>
      <!-- 20261124 Claude (RT-A14/RT-A15): the additional facilities visited during the encounter
           (header LOC participants, see cda2fhir-Location.xslt), after the first location. -->
      <xsl:for-each select="/cda:ClinicalDocument/cda:participant[@typeCode = 'LOC'][not(@nullFlavor)][cda:associatedEntity[@classCode = 'SDLOC']]">
        <location>
          <location>
            <reference value="urn:uuid:{@lcg:uuid}" />
          </location>
        </location>
      </xsl:for-each>
      <xsl:if test="cda:location/cda:healthCareFacility/cda:serviceProviderOrganization[not(@nullFlavor)]">
        <serviceProvider>
          <reference value="urn:uuid:{cda:location/cda:healthCareFacility/cda:serviceProviderOrganization/@lcg:uuid}" />
        </serviceProvider>
      </xsl:if>

    </Encounter>
  </xsl:template>

  <!-- 20260729 Claude: removed dead template match="cda:code" mode="encounter" - a repo-wide search confirms nothing
       invokes mode="encounter"; Encounter.type is built inline in the main template above -->

  <!-- 20261212 Claude (SG decision 2026-12-12, option 1): Encounter.diagnosis.rank. Context: the Problem Observation
       of an Encounter Diagnosis. A sender may nest a Rank observation (QRDA template 24.3.166, SNOMED 263486008,
       value INT) under it; it used to become an Observation that nothing referenced. The template is now on the
       suppress list (no Observation), and its value is written here when it is a whole number of 1 or more:
       rank is a FHIR positiveInt, so a 0 is not carried. -->
  <xsl:template name="encounter-diagnosis-rank">
    <xsl:variable name="vRank" select="normalize-space((cda:entryRelationship/cda:observation[cda:templateId/@root = '2.16.840.1.113883.10.20.24.3.166']/cda:value/@value)[1])" />
    <xsl:if test="matches($vRank, '^[0-9]+$') and xs:integer($vRank) ge 1">
      <rank value="{xs:integer($vRank)}" />
    </xsl:if>
  </xsl:template>
</xsl:stylesheet>
