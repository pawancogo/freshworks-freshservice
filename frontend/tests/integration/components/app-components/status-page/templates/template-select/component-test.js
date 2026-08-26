import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
	mountReactComponentForSelector,
	StubReactComponent,
} from 'freshservice/tests/lib/react-mfe-test-utils';
import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';

module(
	'Integration | Component | app-component/status-page/templates/template-select',
	function (hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(function () {
			this.sinon = getSinonContext();
			this.selectorId =
				REACT_COMPONENTS_MAP.statusPage.templates_selector_panel.selectorId;

			// Stub user with necessary permission to manage status page configs
			stubCurrentUser({
				id: 123,
				name: 'Test User',
				email: 'test@example.com',
				privileges: ['manage_status_page_configs'],
			});

			// Stub current account
			stubCurrentAccount({
				id: 456,
				name: 'Test Account',
				subdomain: 'testaccount',
			});

			// Setup test values and stubs
			this.onSelectChangeStub = this.sinon.stub(); // callback for template selection
			this.statusPage = { id: 1 }; // mock status page
			this.type = 'incident'; // template type

			// Setup stubs for MFE loading (remoteEntry, eval, props capturing, etc.)
			this.reactComponentStub = new StubReactComponent();
		});

		hooks.afterEach(function () {
			// Restore sinon sandbox and eval stub after each test
			this.reactComponentStub.restore();
			this.sinon.restore();
		});

		test('it shows loader, renders React MFE, and passes props correctly', async function (assert) {
			// Render the TemplateSelect component with required inputs
			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			// Assert that loader is visible before the MFE mounts
			assert
				.dom('.template-selector-columns')
				.exists('Loader is shown before MFE mounts');

			// Simulate the React MFE being mounted and send lifecycle event
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			// Loader should be hidden once the MFE lifecycle event triggers
			assert
				.dom('.template-selector-columns')
				.doesNotExist('Loader is hidden after MFE mounts');

			// Check that React component received correct props
			const props = this.reactComponentStub.capturedProps;
			assert.ok(props, 'React component received props');
			assert.strictEqual(props.type, 'incident', 'Type prop is passed');
			assert.deepEqual(
				props.statusPage,
				this.statusPage,
				'StatusPage prop is passed'
			);
			assert.true(
				props.hasStatusPageManagePermission,
				'Permission prop is true'
			);
			assert.ok(props.onSelectChange, 'onSelectChange callback is passed');

			// Simulate a user selecting a template and assert that the callback is invoked
			const selectedTemplate = {
				title: 'Example Title',
				description: 'Some details',
			};
			props.onSelectChange(selectedTemplate);

			assert.ok(
				this.onSelectChangeStub.calledOnceWith(selectedTemplate),
				'onSelectChange is triggered with correct data'
			);
		});

		test('it passes account information to React component', async function (assert) {
			// Render the component
			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			// Mount the React component
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			// Verify account prop is passed correctly
			const props = this.reactComponentStub.capturedProps;
			assert.ok(props.account, 'Account prop is passed');
			assert.strictEqual(props.account.id, 456, 'Account ID is correct');
			assert.strictEqual(props.account.name, 'Test Account', 'Account name is correct');
			assert.strictEqual(props.account.subdomain, 'testaccount', 'Account subdomain is correct');
		});

		test('it passes user information to React component', async function (assert) {
			// Render the component
			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			// Mount the React component
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			// Verify user prop is passed correctly
			const props = this.reactComponentStub.capturedProps;
			assert.ok(props.user, 'User prop is passed');
			assert.strictEqual(props.user.id, 123, 'User ID is correct');
			assert.strictEqual(props.user.name, 'Test User', 'User name is correct');
			assert.strictEqual(props.user.email, 'test@example.com', 'User email is correct');
		});

		test('it does not render MFE when user lacks permission', async function (assert) {
			// Override current user with no privileges
			stubCurrentUser({ 
				id: 789,
				name: 'Limited User',
				email: 'limited@example.com',
				privileges: [] 
			});

			// Render the component again without permissions
			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			// Simulate mount event for MFE
			await mountReactComponentForSelector(this.selectorId);
			await settled();

			// Since user lacks permission, the prop should be false
			const props = this.reactComponentStub.capturedProps;
			assert.false(
				props.hasStatusPageManagePermission,
				'Permission prop is false'
			);
			
			// But user info should still be passed
			assert.ok(props.user, 'User prop is still passed');
			assert.strictEqual(props.user.id, 789, 'User ID matches limited user');
		});

		test('it handles different template types', async function (assert) {
			// Test with "Change" type
			this.set('type', 'Change');

			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			await mountReactComponentForSelector(this.selectorId);
			await settled();

			const props = this.reactComponentStub.capturedProps;
			assert.strictEqual(props.type, 'Change', 'Change type is passed correctly to React component');
		});

		test('it passes all required props for React component to function', async function (assert) {
			await render(hbs`
				<AppComponents::StatusPage::Templates::TemplateSelect
					@statusPage={{this.statusPage}}
					@type={{this.type}}
					@onSelectChange={{this.onSelectChangeStub}}
				/>
			`);

			await mountReactComponentForSelector(this.selectorId);
			await settled();

			const props = this.reactComponentStub.capturedProps;
			
			// Verify all critical props exist
			assert.ok(props.statusPage, 'statusPage prop exists');
			assert.ok(props.type, 'type prop exists');
			assert.notStrictEqual(props.hasStatusPageManagePermission, undefined, 'permission prop exists');
			assert.ok(props.onSelectChange, 'onSelectChange callback exists');
			assert.ok(props.account, 'account prop exists');
			assert.ok(props.user, 'user prop exists');

			// Verify account structure
			assert.ok(props.account.id, 'account has id');
			assert.ok(props.account.name, 'account has name');
			assert.ok(props.account.subdomain, 'account has subdomain');

			// Verify user structure
			assert.ok(props.user.id, 'user has id');
			assert.ok(props.user.name, 'user has name');
			assert.ok(props.user.email, 'user has email');
		});
	}
);
