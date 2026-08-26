import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | Admin | Account Mode | Mode Switch Validator', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it shows loading state when loading is true', async function (assert) {
		assert.expect(3);

		this.setProperties({
			loading: true,
			isMspMode: false,
			preValidationState: true,
			issues: { valid: true }
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-loading-state"]').exists('Loading state should be shown');
		assert.dom('[data-test-id="am-validator-loading-text"]').exists('Loading text should be shown');
		assert.dom('[data-test-id="am-validator-msp-prevalidation"]').doesNotExist('Pre-validation content should be hidden while loading');
	});

	test('it shows MSP pre-validation section when switching ESM to MSP', async function (assert) {
		assert.expect(3);

		this.setProperties({
			loading: false,
			isMspMode: false,
			preValidationState: true,
			issues: { valid: true },
			multiPortalEnabled: true
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
				@multiPortalEnabled={{this.multiPortalEnabled}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-msp-prevalidation"]').exists('MSP pre-validation content should be shown');
		assert.dom('[data-test-id="am-validator-msp-kb-link"]').exists('MSP KB link should be shown');
		assert.dom('[data-test-id="am-validator-esm-prevalidation"]').doesNotExist('ESM pre-validation content should not be shown');
	});

	test('it shows ESM pre-validation section when switching MSP to ESM', async function (assert) {
		assert.expect(3);

		this.setProperties({
			loading: false,
			isMspMode: true,
			preValidationState: true,
			issues: { valid: true },
			multiPortalEnabled: true
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
				@multiPortalEnabled={{this.multiPortalEnabled}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-esm-prevalidation"]').exists('ESM pre-validation content should be shown');
		assert.dom('[data-test-id="am-validator-esm-kb-link"]').exists('ESM KB link should be shown');
		assert.dom('[data-test-id="am-validator-msp-prevalidation"]').doesNotExist('MSP pre-validation content should not be shown');
	});

	test('it uses low-plan MSP pre-validation when multiPortalEnabled is false', async function (assert) {
		assert.expect(3);

		this.setProperties({
			loading: false,
			isMspMode: false,
			preValidationState: true,
			issues: { valid: true },
			multiPortalEnabled: false
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
				@multiPortalEnabled={{this.multiPortalEnabled}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-msp-prevalidation"]').exists('MSP pre-validation content should be shown');
		assert.dom('[data-test-id="am-validator-msp-kb-link"]').doesNotExist('Low plan copy has no MSP KB link');
		assert.dom('[data-test-id="am-validator-esm-prevalidation"]').doesNotExist('ESM pre-validation content should not be shown');
	});

	test('it uses low-plan ESM pre-validation when multiPortalEnabled is false', async function (assert) {
		assert.expect(3);

		this.setProperties({
			loading: false,
			isMspMode: true,
			preValidationState: true,
			issues: { valid: true },
			multiPortalEnabled: false
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
				@multiPortalEnabled={{this.multiPortalEnabled}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-esm-prevalidation"]').exists('ESM pre-validation content should be shown');
		assert.dom('[data-test-id="am-validator-esm-kb-link"]').doesNotExist('Low plan copy has no ESM KB link');
		assert.dom('[data-test-id="am-validator-msp-prevalidation"]').doesNotExist('MSP pre-validation content should not be shown');
	});

	test('it renders issues state when preValidationState is false and issues are invalid', async function (assert) {
		assert.expect(2);

		this.setProperties({
			loading: false,
			isMspMode: false,
			preValidationState: false,
			issues: {
				valid: false,
				portals_to_review: [{ id: 1, name: 'Portal A' }],
				solution_categories_to_review: [{ id: 1, name: 'Category A' }]
			}
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-issues-state"]').exists('Issues state should be shown');
		assert.dom('[data-test-id="am-issues-container"]').exists('Issues component should be rendered');
	});

	test('it does not render issues state when issues are valid', async function (assert) {
		assert.expect(1);

		this.setProperties({
			loading: false,
			isMspMode: false,
			preValidationState: false,
			issues: {
				valid: true,
				portals_to_review: [],
				solution_categories_to_review: []
			}
		});

		await render(hbs`
			<Admin::AccountMode::List::ModeSwitchValidator
				@loading={{this.loading}}
				@issues={{this.issues}}
				@isMspMode={{this.isMspMode}}
				@preValidationState={{this.preValidationState}}
			/>
		`);

		assert.dom('[data-test-id="am-validator-issues-state"]').doesNotExist('Issues state should be hidden for valid response');
	});
});
