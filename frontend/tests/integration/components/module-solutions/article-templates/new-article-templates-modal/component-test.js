import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { mountReactComponentForSelector, StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';
import NewArticleTemplatesModal from 'freshservice/tests/pages/components/module-solutions/new-article-templates-modal';

const DOM_ELEMENT_ID = 'new-article-templates-modal';

module('Integration | Component | module-solutions/article-templates/new-article-templates-modal', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function() {
		const sinon = getSinonContext();

		this.toggleModal = sinon.spy();
		this.isOpen = true;

		this.router = this.owner.lookup('service:router');
		this.solutions = this.owner.lookup('service:solutions');

		sinon.stub(this.router, 'transitionTo');
	});

	// Each test that calls mountReactComponentForSelector stores the channel here.
	// afterEach closes both ports so port2.onmessage callbacks don't retain the
	// component reference beyond the test, and the window 'message' listener added
	// by RenderReactComponent.listenToReactMessage() self-removes when the init
	// event is dispatched by mountReactComponentForSelector.
	hooks.afterEach(function() {
		this.channel?.port1.close();
		this.channel?.port2.close();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::ArticleTemplates::NewArticleTemplatesModal
				@toggleModal={{this.toggleModal}}
				@isOpen={{this.isOpen}}
			/>
		`);
	}

	module('Rendering', function() {
		test('should render the react component wrapper with the correct id', async function(assert) {
			await renderComponent.call(this);

			assert.ok(NewArticleTemplatesModal.isVisible, 'should render the react component wrapper');

			// Dispatching the init event removes the window 'message' listener that
			// RenderReactComponent adds on insert. Without this call the listener would
			// remain active after the component is torn down by setupRenderingTest.
			this.channel = await mountReactComponentForSelector(DOM_ELEMENT_ID);
		});
	});

	module('props.onClose callback', function(hooks) {
		hooks.beforeEach(function() {
			this.reactStub = new StubReactComponent();
		});

		hooks.afterEach(function() {
			this.reactStub.restore();
		});

		test('should invoke toggleModal when the onClose prop is called by the React component', async function(assert) {
			await renderComponent.call(this);
			await settled();

			const props = this.reactStub.capturedProps;
			assert.ok(props, 'should pass props to the React component');

			props.onClose();
			await settled();

			assert.ok(this.toggleModal.calledOnce, 'should call toggleModal when onClose is invoked');
		});
	});

	module('messageCallback', function() {
		test('should set article prefill, toggle the modal, and navigate on a valid dataShared message | TC-61814858 | TC-61814859 | TC-61814862' , async function(assert) {
			const sinon = getSinonContext();
			const setNewArticlePrefillSpy = sinon.spy(this.solutions, 'setNewArticlePrefill');

			await renderComponent.call(this);
			this.channel = await mountReactComponentForSelector(DOM_ELEMENT_ID);

			this.channel.port1.postMessage({
				action: 'dataShared',
				payload: {
					type: 'solutions',
					templateData: { title: 'VPN Setup', content: '<p>Steps here</p>', id: 42 },
				},
			});
			await settled();

			assert.ok(
				setNewArticlePrefillSpy.calledOnceWith({
					title: 'VPN Setup',
					description: '<p>Steps here</p>',
					templateId: 42,
				}),
				'should call setNewArticlePrefill with mapped title, description, and templateId'
			);
			assert.ok(this.toggleModal.calledOnce, 'should call toggleModal to close the picker');
			assert.ok(
				this.router.transitionTo.calledOnceWith('solutions.articles.new'),
				'should navigate to the new article page'
			);
		});

		test('should not trigger any side effects when message action is not dataShared', async function(assert) {
			await renderComponent.call(this);
			this.channel = await mountReactComponentForSelector(DOM_ELEMENT_ID);

			this.channel.port1.postMessage({
				action: 'someOtherAction',
				payload: { type: 'articleTemplate', templateData: { title: 'Title' } },
			});
			await settled();

			assert.notOk(this.toggleModal.called, 'should not call toggleModal for unrecognised action');
			assert.notOk(this.router.transitionTo.called, 'should not navigate for unrecognised action');
		});

		test('should not trigger any side effects when payload type is not articleTemplate', async function(assert) {
			await renderComponent.call(this);
			this.channel = await mountReactComponentForSelector(DOM_ELEMENT_ID);

			this.channel.port1.postMessage({
				action: 'dataShared',
				payload: { type: 'someOtherType', templateData: { title: 'Title' } },
			});
			await settled();

			assert.notOk(this.toggleModal.called, 'should not call toggleModal for wrong payload type');
			assert.notOk(this.router.transitionTo.called, 'should not navigate for wrong payload type');
		});

		test('should not trigger any side effects when templateData is absent', async function(assert) {
			await renderComponent.call(this);
			this.channel = await mountReactComponentForSelector(DOM_ELEMENT_ID);

			this.channel.port1.postMessage({
				action: 'dataShared',
				payload: { type: 'solutions', templateData: null },
			});
			await settled();

			assert.notOk(this.toggleModal.called, 'should not call toggleModal when templateData is null');
			assert.notOk(this.router.transitionTo.called, 'should not navigate when templateData is null');
		});
	});
});
