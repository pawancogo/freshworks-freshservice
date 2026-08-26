import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor } from '@ember/test-helpers';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setLocaleAndTimeZoneForMoment } from 'freshservice/tests/lib/set-locale-timezone-moment';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupD3 } from 'freshservice/tests/lib/test-helpers/setup-d3';
import sams from 'freshservice/mirage/fixtures/sams';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sinon from 'sinon';
import samRelationships from 'freshservice/tests/pages/components/module-sam/sam-relationships';
import { set } from '@ember/object';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import moduleSamData from 'freshservice/mirage/constants/module-sam';

const SELECTED_SOFTWARE = sams.find((app) => app.id === 3);

// Stub currentAccount service
const CURRENT_ACCOUNT_STUB = {
	currencySymbol: '$',
	dateFormat: '1', // US Date format
	timeFormat: '12h',
	isSingleWsMode: false,
	currentWorkspaceId: 1
};

function genRelationshipData(nodeCount, childCount, edgeCount) {
    return this.server.create('relationship-map', {
        nodeCount: nodeCount,
        childCount: childCount,
        meta: {
            edge_count: edgeCount
        }
    });
}

module('Integration | Component | module-sam | details | relationship', function(hooks) {
    setupRenderingTest(hooks);
    setupMirage(hooks);
    setupTranslations(hooks);
    setupSinonSandbox(hooks);
    setLocaleAndTimeZoneForMoment(hooks);
		setupD3(hooks);

    hooks.beforeEach(async function() {
        this.store = this.owner.lookup('service:store');
        stubCurrentAccount(CURRENT_ACCOUNT_STUB);
        this.set('model', {
            'sam': SELECTED_SOFTWARE
        });
        let workspace = await this.store.findRecord('workspace', 8);
        set(this, 'model.sam.workspace', workspace);
    });

    // actions and togglesz
    test('it should display not found page if no edges is available' , async function(assert) {
        genRelationshipData.call(this, 1, 0, 0);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        assert.ok(samRelationships.isRelationshipNotFoundPageVisible, 'Relationship empty state should be visible on empty data');
    });

    test('it should display not found page if no data is available' , async function(assert) {
        genRelationshipData.call(this, 0, 0, 0);
        var mockRequest = sinon.fake.returns({
            relationships: this.server.db.relationshipMaps[0],
            meta: this.server.db.relationshipMaps[0].meta
        });
		this.server.get('/api/_/applications/:id/relationships', mockRequest, 400);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        assert.ok(samRelationships.isRelationshipNotFoundPageVisible, 'Relationship empty state should be visible on request failure');
    });

    test('should be able to toggle between map and list view', async function(assert) {
        genRelationshipData.call(this, 3, 3, 2);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        assert.ok(samRelationships.isListView, 'Initial load list view should be visible');
        await samRelationships.mapViewToggleButton();
        assert.ok(samRelationships.isMapView, 'Map view should be visible');
        await waitFor(samRelationships.mapNodeConnector);
        await samRelationships.listViewToggleButton();
        assert.ok(samRelationships.isListView, 'List view should be visible');
    });

    test('link should be directed to the full app map page', async function(assert) {
        genRelationshipData.call(this, 3, 3, 2);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        assert.ok(samRelationships.mapFullPageNavigateBtn, '/a/applications/3/relationship-maps', 'Navigation link should take to full app map page');
    });

    // // list view
    test('should render all items in the list view', async function(assert) {
        const data = genRelationshipData.call(this, 3, 2, 1);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        let edges = data.edges.map(edge => edge.stream == 'down' ? edge.target_id : edge.source_id);
        assert.equal(samRelationships.relationshipListTable[0].rows.length, edges.length, 'No of nodes should match table row count');
        const row = samRelationships.relationshipListTable[0].rows[0];
        const nodesOnEdge = data.nodes.filter((node) => node.id == edges[0]);
        assert.equal(row.links.length, nodesOnEdge.length, 'Nodes for each edge should be rendered correctly');
    });

    test('on deleting a entity delete dialog should be displayed on confirmation data should be reloaded', async function(assert) {
        stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);
				const successFlash = spyFlashMessage('success');
        const deleteMockRequest = sinon.fake.returns({});
        const relationshipDataMockRequest = sinon.fake.returns({
            relationships: {
                nodes: [{
                    id: 1,
                    type: 'asset',
                    name: 'Fantastic'
                }],
                edges: [{
                    relationship_name: 'uses',
                    source_id: 0,
                    stream: 'down',
                    target_id: 1
                }],
            },
            meta: {edge_count: 1}
        });
        this.server.delete('/api/_/relationships/:id', deleteMockRequest, 200);
        this.server.get('/api/_/applications/:id/relationships', relationshipDataMockRequest, 200);
        genRelationshipData.call(this, 3, 3, 2);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        await samRelationships.onRelationshipRowHover();
        await samRelationships.nodeDeleteButton();
        assert.ok(samRelationships.isRelationshipDeleteModalVisible, 'On delete modal is shown');
        await samRelationships.modalDeleteConfirmBtn();
        assert.ok(successFlash.calledOnce, 'Success Toastr was called');
        assert.ok(deleteMockRequest.calledOnce, 'API is triggered Once');
        assert.ok(relationshipDataMockRequest.calledTwice, 'Relationship data is reloaded');
    });

    test('on delete if api error display toastr failure message', async function(assert) {
				stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);
        const errorFlash = spyFlashMessage('danger');
        const deleteMockRequest = sinon.fake.returns({});
        this.server.delete('/api/_/relationships/:id', deleteMockRequest, 500);
        genRelationshipData.call(this, 3, 3, 2);
        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);
        await samRelationships.onRelationshipRowHover();
        await samRelationships.nodeDeleteButton();
        await samRelationships.modalDeleteConfirmBtn();
        assert.ok(errorFlash.calledOnce, 'Error Toastr was called');
    });

    test('it doesn`t have add new relationship button without manage_ci privilege and esm_enhancements flag', async function(assert) {
        genRelationshipData.call(this, 0, 0, 0);
        stubCurrentUser(moduleSamData.VIEW_CI_STUB_USER);

        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);

        assert.dom('[data-test-id="add-new-relationship"]').doesNotExist();
    });

    test('it has add new relationship button with manage_ci privilege and without esm_enhancements flag', async function(assert) {
        genRelationshipData.call(this, 0, 0, 0);
        stubCurrentUser(moduleSamData.MANAGE_CI_STUB_USER);

        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);

        assert.dom('[data-test-id="add-new-relationship"]').exists();
    });

    test('it has add new relationship button checkbox with manage_ci and esm_enhancements flag', async function(assert) {
        genRelationshipData.call(this, 0, 0, 0);
        stubCurrentUser(moduleSamData.PRIVILEGED_WORKSPACE_STUB_USER);
        stubCurrentAccount({temp_features: []});

        await render(hbs `<ModuleSam::Details::Relationships @model={{this.model}}/>`);

        assert.dom('[data-test-id="add-new-relationship"]').exists();
    });
});
