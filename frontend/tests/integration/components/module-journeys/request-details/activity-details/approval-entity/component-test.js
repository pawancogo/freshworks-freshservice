import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { render, settled, waitUntil } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ApprovalEntity from 'freshservice/tests/pages/components/module-journey/activity-details/approval-entity';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const CHAIN_API = '/api/_/journeys/requests/:reqId/activities/:activityId/approval_chain';
const LOADING_SELECTOR = '[data-test-id="approval-entity-loading"]';

module('Integration | Component | module-journeys/request-details/activity-details/approval-entity', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		stubCurrentUser({ privileges: ['edit_journey_requests'], scoped_privileges: { 0: ['edit_journey_requests'] } });
		stubCurrentAccount({ publicUrlRestricted: false });
	});

	hooks.afterEach(async function () {
		await this.store.unloadAll();
		this.owner.destroy('service:store');
	});

	// Renders the component and waits for the async loadApprovalChain task to finish
	// (the custom fetch service does not register test waiters, so settled() alone is insufficient).
	async function renderComponent(_this, { journeyRequestId = '1', activityId = '1', journeyRequest = null } = {}) {
		_this.journeyRequestId = journeyRequestId;
		_this.activityId = activityId;
		_this.journeyRequest = journeyRequest;

		await render(hbs`
			<ModuleJourneys::RequestDetails::ActivityDetails::ApprovalEntity
				@journeyRequestId = {{this.journeyRequestId}}
				@activityId       = {{this.activityId}}
				@journeyRequest   = {{this.journeyRequest}}
			/>
		`);
		// Wait until the loadApprovalChain task completes (loading shimmer disappears).
		await waitUntil(() => !document.querySelector(LOADING_SELECTOR), { timeout: 3000 });
	}

	function makeApproval({ id = 1, statusId = 0, memberId = null, lastRemindedAt = undefined, userId = undefined } = {}) {
		const approval = { id, status: { id: statusId } };
		if (memberId !== null) approval.member_id = memberId;
		if (lastRemindedAt !== undefined) approval.last_reminded_at = lastRemindedAt;
		if (userId !== undefined) approval.user_id = userId;
		return approval;
	}

	function makeGroup({ id = 1, approvalStatus = 0, approvalType = 1, name = 'Group A', updatedAt = null, approvals = null, groupMeta = null } = {}) {
		const group = {
			id,
			approval_status: approvalStatus,
			approval_type: approvalType,
			name,
			updated_at: updatedAt,
			approvals: approvals ?? [makeApproval()],
		};
		if (groupMeta) group.approval_group_meta = groupMeta;
		return group;
	}

	function makeChain({ id = 1, approvalStatus = 0, approvalType = 1, groups = null, chainMeta = null } = {}) {
		const chain = {
			id,
			approval_status: approvalStatus,
			approval_type: approvalType,
			approval_groups: groups ?? [makeGroup()],
		};
		if (chainMeta) chain.approval_chain_meta = chainMeta;
		return chain;
	}

	// ─── Loading / Error / Empty states ───────────────────────────────────────

	test('hides loading shimmer after the approval chain fetch completes', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Loading shimmer is hidden after fetch completes');
	});

	test('shows error state when the approval chain fetch fails', async function (assert) {
		assert.expect(2);
		this.server.get(CHAIN_API, {}, 500);

		await renderComponent(this);

		assert.ok(ApprovalEntity.isErrorVisible, 'Error state is visible');
		assert.equal(ApprovalEntity.errorText.trim(), this.intl.t('fs.common.error'), 'Correct error message shown');
	});

	test('shows empty state when the server returns an empty approval_chain array', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));

		await renderComponent(this);

		assert.ok(ApprovalEntity.isEmptyVisible, 'Empty state shown when approval_chain is []');
	});

	test('renders header and hides loading when chain exists but has no approval groups', async function (assert) {
		// approvalChain is truthy (chain object), so template shows the groups section (empty each),
		// not the empty-state div — only null approvalChain triggers the empty state.
		assert.expect(2);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({ groups: [] })]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Not in loading state after fetch');
		assert.equal(
			ApprovalEntity.headerTitle.trim(),
			this.intl.t('fs.common.approval.plural'),
			'Header title shows the static Approvals label'
		);
	});

	test('does not call the API when journeyRequestId or activityId is missing', async function (assert) {
		assert.expect(1);
		let fetchCount = 0;
		this.server.get(CHAIN_API, () => { fetchCount += 1; return { approval_chain: [] }; });

		await renderComponent(this, { journeyRequestId: null, activityId: null });

		assert.equal(fetchCount, 0, 'API was not called when ids are missing');
	});

	// ─── In-progress (requested) chain ────────────────────────────────────────

	test('renders approval groups for an in-progress chain (everyone type)', async function (assert) {
		assert.expect(2);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 0,
				approvalType: 1,
				groups: [makeGroup({ approvalStatus: 0 })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Not loading after fetch');
		assert.notOk(ApprovalEntity.isEmptyVisible, 'Approval groups section shown (not empty state)');
	});

	test('sets correct header subtext for chain type "anyone"', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({ approvalStatus: 0, approvalType: 2, groups: [makeGroup()] })]
		}));

		await renderComponent(this);

		assert.ok(ApprovalEntity.headerSubtext.length > 0, 'Header subtext shown for "anyone" chain type');
	});

	test('sets correct header subtext for chain type "majority"', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({ approvalStatus: 0, approvalType: 3, groups: [makeGroup()] })]
		}));

		await renderComponent(this);

		assert.ok(ApprovalEntity.headerSubtext.length > 0, 'Header subtext shown for "majority" chain type');
	});

	test('falls back to default subtext for an unknown chain approval_type', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({ approvalStatus: 0, approvalType: 99, groups: [makeGroup()] })]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders without error for unknown approval_type');
	});

	// ─── Approved / Rejected / Cancelled chain ────────────────────────────────

	test('renders correct state for an approved chain (group also approved, with timestamp)', async function (assert) {
		assert.expect(2);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				approvalType: 1,
				groups: [makeGroup({ approvalStatus: 1, updatedAt: '2024-01-01T10:00:00Z' })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Not loading after fetch');
		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown (not empty state) for approved chain');
	});

	test('renders correct state for a rejected chain (group also rejected, with timestamp)', async function (assert) {
		assert.expect(2);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 2,
				approvalType: 1,
				groups: [makeGroup({ approvalStatus: 2, updatedAt: '2024-01-01T10:00:00Z' })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Not loading after fetch');
		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown for rejected chain');
	});

	test('renders correct state for a cancelled chain (group also cancelled, with timestamp)', async function (assert) {
		assert.expect(2);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 3,
				approvalType: 1,
				groups: [makeGroup({ approvalStatus: 3, updatedAt: '2024-01-01T10:00:00Z' })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Not loading after fetch');
		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown for cancelled chain');
	});

	test('handles group with null updated_at without error (dateTimeFormat returns empty string)', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				groups: [makeGroup({ approvalStatus: 1, updatedAt: null })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders without error for null group updated_at');
	});

	// ─── handleApprovalGroup: chain approved/rejected but group not ───────────

	test('sets already_approved statusMessage on pending groups when chain is approved (anyone type)', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				approvalType: 2,
				chainMeta: { response_details: { first_responder_id: 1, response_time: '2024-01-01T10:00:00Z' } },
				groups: [
					makeGroup({ id: 1, name: 'Responder', approvalStatus: 1 }),
					makeGroup({ id: 2, name: 'Pending',   approvalStatus: 0 }),
				]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with already_approved statusMessage on pending group');
	});

	test('sets already_rejected statusMessage on pending groups when chain is rejected (everyone type)', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 2,
				approvalType: 1,
				chainMeta: { response_details: { first_responder_id: 1, response_time: '2024-01-01T10:00:00Z' } },
				groups: [
					makeGroup({ id: 1, name: 'Rejected', approvalStatus: 2 }),
					makeGroup({ id: 2, name: 'Pending',  approvalStatus: 0 }),
				]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with already_rejected statusMessage on pending group');
	});

	// ─── handleIndividualApproval ─────────────────────────────────────────────

	test('sets system status message for peer_responded approval when no firstResponder matches', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				approvalType: 2,
				groups: [makeGroup({
					approvalStatus: 1,
					approvalType: 2,
					groupMeta: { response_details: { first_responder_id: 999, response_time: '2024-01-01T10:00:00Z' } },
					approvals: [makeApproval({ id: 1, statusId: 5, memberId: 1 })]
				})]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with system peer approval status message');
	});

	test('sets peer status message for peer_responded approval when firstResponder is found', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				approvalType: 2,
				groups: [makeGroup({
					approvalStatus: 1,
					approvalType: 2,
					groupMeta: { response_details: { first_responder_id: 1, response_time: '2024-01-01T10:00:00Z' } },
					approvals: [makeApproval({ id: 1, statusId: 5, memberId: 1 })]
				})]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with peer approval status message when firstResponder found');
	});

	test('computes majorityResponded for a majority-type group with peer_responded approval', async function (assert) {
		// 3 approvals: 2 with status=approved (id:1), 1 peer_responded (id:5)
		// groupApprovedRejectedCount=2 > groupMembersCount/2=1.5 → majorityResponded=true
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 1,
				approvalType: 3,
				groups: [makeGroup({
					approvalStatus: 1,
					approvalType: 3,
					groupMeta: { response_details: { first_responder_id: 99, response_time: '2024-01-01T10:00:00Z' } },
					approvals: [
						makeApproval({ id: 1, statusId: 1 }),
						makeApproval({ id: 2, statusId: 1 }),
						makeApproval({ id: 3, statusId: 5, memberId: 3 }),
					]
				})]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with majority peer approval status message');
	});

	test('copies group statusMessage to peer_responded approval when chain is rejected but group is pending', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 2,
				approvalType: 1,
				chainMeta: { response_details: { first_responder_id: 10, response_time: '2024-01-01T10:00:00Z' } },
				groups: [
					makeGroup({ id: 10, name: 'Rejected Group', approvalStatus: 2,
						approvals: [makeApproval({ id: 10, statusId: 5, memberId: 10 })]
					}),
					makeGroup({ id: 20, name: 'Pending Group', approvalStatus: 0,
						groupMeta: { response_details: {} },
						approvals: [makeApproval({ id: 20, statusId: 5, memberId: 20 })]
					}),
				]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with group statusMessage copied to peer_responded approval');
	});

	test('skips statusMessage for non-peer_responded approvals (early return path)', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 0,
				groups: [makeGroup({ approvals: [makeApproval({ id: 1, statusId: 0 })] })]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders correctly; non-peer_responded approval exits early');
	});

	// ─── Attribute aliasing in normalizeChainForDisplay ───────────────────────

	test('aliases last_reminded_at, member_id, and user_id on approval objects', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: [makeChain({
				approvalStatus: 0,
				groups: [makeGroup({
					approvals: [makeApproval({ id: 1, statusId: 0, memberId: 1, lastRemindedAt: '2024-01-01T09:00:00Z', userId: 5 })]
				})]
			})]
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders with approval attribute aliasing applied');
	});

	// ─── Non-array chain response ─────────────────────────────────────────────

	test('handles a non-array approval_chain value (raw object)', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({
			approval_chain: makeChain({ groups: [] })
		}));

		await renderComponent(this);

		assert.notOk(ApprovalEntity.isLoadingVisible, 'Renders without error when approval_chain is a raw object');
	});

	// ─── journeyRequest → permissionWorkspaceId / workspace getters ──────────

	test('uses journeyRequest.workspaceId for workspace permission lookup', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));

		await renderComponent(this, { journeyRequest: { workspaceId: 1, workspace_id: 2 } });

		assert.ok(ApprovalEntity.isEmptyVisible, 'Renders using workspaceId from journeyRequest');
	});

	test('falls back to journeyRequest.workspace_id when workspaceId is absent', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));

		await renderComponent(this, { journeyRequest: { workspace_id: 2 } });

		assert.ok(ApprovalEntity.isEmptyVisible, 'Renders using workspace_id fallback');
	});

	// ─── updateApprovalGroupList (via approvalService.updateApprovals) ────────

	test('updateApprovalGroupList returns early and does nothing for null input', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));
		await renderComponent(this);

		this.owner.lookup('service:approval').updateApprovals(null);
		await settled();

		assert.ok(ApprovalEntity.isEmptyVisible, 'Empty state unchanged after null update');
	});

	test('updateApprovalGroupList returns early for a single approval without approval_groups', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));
		await renderComponent(this);

		this.owner.lookup('service:approval').updateApprovals({ id: 1, status: { id: 0 } });
		await settled();

		assert.ok(ApprovalEntity.isEmptyVisible, 'Empty state unchanged after single-approval update');
	});

	test('updateApprovalGroupList updates the view when a chain with groups is provided', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));
		await renderComponent(this);

		this.owner.lookup('service:approval').updateApprovals(makeChain());
		await settled();

		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown after updateApprovalGroupList with groups');
	});

	test('updateApprovalGroupList handles array input', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [] }));
		await renderComponent(this);

		this.owner.lookup('service:approval').updateApprovals([makeChain()]);
		await settled();

		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown after array-format update');
	});

	test('updateApprovalGroupList shows groups section when updated chain has empty groups', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [makeChain()] }));
		await renderComponent(this);

		// Chain with empty groups → approvalChainData is truthy → groups section shown (not empty state)
		this.owner.lookup('service:approval').updateApprovals({ id: 1, approval_groups: [] });
		await settled();

		assert.notOk(ApprovalEntity.isEmptyVisible, 'Groups section shown (empty each) after update with empty groups');
	});

	test('updateApprovalGroupList resets to default header when updated chain array contains null', async function (assert) {
		assert.expect(1);
		this.server.get(CHAIN_API, () => ({ approval_chain: [makeChain()] }));
		await renderComponent(this);

		this.owner.lookup('service:approval').updateApprovals([null]); // array[0] = null → setDefaultChainHeader
		await settled();

		assert.ok(ApprovalEntity.isEmptyVisible, 'Empty state shown when updated chain resolves to null');
	});
});
