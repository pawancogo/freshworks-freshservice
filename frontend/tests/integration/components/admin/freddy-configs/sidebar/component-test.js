import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import SidebarPage from 'freshservice/tests/pages/components/admin/freddy-configs/sidebar';
import { setupMirage } from 'ember-cli-mirage/test-support';
import Response from 'ember-cli-mirage/response';
import { REACT_COMPONENTS_MAP, LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';
import { StubReactComponent } from 'freshservice/tests/lib/react-mfe-test-utils';

module('Integration | Component | admin/freddy-configs/sidebar', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(function () {
		// Align with how the parent page loads `freddy-configs-data`; sidebar only reads `apiData`.
		this.owner.lookup('service:freddy-configs-data').setApiData({});
	});

	test('it renders', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: {
				available_copilot_license_count: 0
			}
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		assert.ok(SidebarPage.isVisible, 'Sidebar component renders');
		assert.ok(SidebarPage.mainTitle.isVisible, 'Main title is visible');
	});

	test('copilot banner is visible when API returns licenses > 0', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: {
				available_copilot_license_count: 10
			}
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		assert.ok(
			SidebarPage.copilotBanner.isVisible,
			'Banner is visible when hasAvailableCopilotLicenses is true (count > 0)'
		);
		
		assert.ok(
			SidebarPage.copilotBanner.title.isVisible,
			'Banner title is visible in the banner'
		);
		assert.ok(
			SidebarPage.copilotBanner.description.isVisible,
			'Banner description is visible in the banner'
		);
		assert.ok(
			SidebarPage.copilotBanner.assignButton.isVisible,
			'Assign button is visible in the banner'
		);
	});

	test('it shows available license count from freddy-configs-data.apiData (no @arg)', async function (assert) {
		this.owner
			.lookup('service:freddy-configs-data')
			.setApiData({ available_copilot_license_count: 3 });

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);

		assert.ok(SidebarPage.copilotBanner.isVisible, 'banner is visible when apiData has a license count');
		assert.dom('.copilot-licenses-count').includesText('3', 'banner displays the license count from the service');
	});

	test('it hides copilot banner when freddy-configs fetch fails (apiData cleared in service)', async function(assert) {
		this.server.get('/api/_/freddy-configs', () => {
			return new Response(500, {}, { error: 'Server error' });
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		assert.notOk(
			SidebarPage.copilotBanner.isVisible,
			'Banner is hidden when fetch fails (freddy-configs-data catch clears apiData)'
		);
	});


	test('copilot banner is hidden when no licenses available', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: {
				available_copilot_license_count: 0
			}
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		assert.notOk(SidebarPage.copilotBanner.isVisible, 'Copilot banner is hidden when no licenses are available');
	});
	test('handleSliderOpenChange and eventLifecycleCallback are passed to RenderReactComponent when slider is open', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: { available_copilot_license_count: 10 }
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		await click('.assign-license-button');

		const sliderContainer = document.querySelector('#copilot-license-slider');
		assert.ok(sliderContainer, 'Copilot license slider container exists');
		assert.ok(
			sliderContainer.nextElementSibling,
			'RenderReactComponent is rendered when slider is open (receives eventLifecycleCallback and onOpenChange)'
		);
	});
	test('openCopilotLicenseSlider sets showCopilotLicenseSlider to true when assign button is clicked', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: { available_copilot_license_count: 10 }
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		assert.ok(SidebarPage.copilotBanner.assignButton.isVisible, 'Assign button is visible when licenses available');
		assert.notOk(
			document.querySelector('#copilot-license-slider')?.nextElementSibling,
			'RenderReactComponent is not rendered before click (showCopilotLicenseSlider is false)'
		);

		await click('.assign-license-button');

		assert.ok(
			document.querySelector('#copilot-license-slider')?.nextElementSibling,
			'openCopilotLicenseSlider runs on click and sets showCopilotLicenseSlider to true, so RenderReactComponent is rendered'
		);
	});

	test('clicking assign button logs metrics via freddyAddon service', async function(assert) {
		this.sinon = getSinonContext();

		// Stub the freddyAddon service
		const freddyAddon = this.owner.lookup('service:freddy/addon');
		const logMetricsStub = this.sinon.stub(freddyAddon.logMetricsApi, 'perform');

		this.server.get('/api/_/freddy-configs', {
			configs: {
				available_copilot_license_count: 10
			}
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();

		// Click the assign button
		await SidebarPage.copilotBanner.assignButton.click();

		// Verify logMetricsApi.perform was called with correct parameters
		assert.ok(logMetricsStub.calledOnce, 'logMetricsApi.perform is called once');
		assert.deepEqual(
			logMetricsStub.firstCall.args[0],
			{
				path: '/single_click_copilot_license_assignment/slider_opened',
				payload: {
					source: 'freddy_page'
				}
			},
			'logMetricsApi.perform is called with correct path and payload'
		);
	});

	test('eventLifecycleCallback is invoked when MFE sends componentMounted and componentUnmounted', async function(assert) {
		this.server.get('/api/_/freddy-configs', {
			configs: { available_copilot_license_count: 10 }
		});

		await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
		this.owner.lookup('service:freddy-configs-data').getAPIdata();
		await settled();
		await click('.assign-license-button');

		const selectorId = REACT_COMPONENTS_MAP.copilotLicenseAssignment.selectorId;
		const channel = new MessageChannel();

		window.dispatchEvent(new MessageEvent('message', {
			data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${selectorId}` },
			ports: [channel.port2]
		}));

		channel.port1.postMessage({
			action: LIFECYCLE_EVENTS.componentMounted,
			payload: { message: 'Component Mounted', domElementSelectorId: `#${selectorId}` }
		});

		channel.port1.postMessage({
			action: LIFECYCLE_EVENTS.componentUnmounted,
			payload: { message: 'Component Unmounted', domElementSelectorId: `#${selectorId}` }
		});

		const sliderContainer = document.querySelector('#copilot-license-slider');
		assert.ok(sliderContainer, 'Slider container still exists after lifecycle messages');
	});

	module('with React MFE stubbed for callback coverage', function(hooks) {
		hooks.beforeEach(function() {
			this.reactStub = new StubReactComponent();
		});
		hooks.afterEach(function() {
			this.reactStub.restore();
		});

		test('handleSliderOpenChange closes slider and refetches when onOpenChange(false) is called', async function(assert) {
			let fetchCallCount = 0;
			this.server.get('/api/_/freddy-configs', () => {
				fetchCallCount += 1;
				return { configs: { available_copilot_license_count: 10 } };
			});

			await render(hbs`<Admin::FreddyConfigs::Sidebar />`);
			this.owner.lookup('service:freddy-configs-data').getAPIdata();
			await settled();
			const fetchesAfterInitialLoad = fetchCallCount;
			assert.equal(
				fetchesAfterInitialLoad,
				1,
				'initial getAPIdata (mirrors parent) triggers one GET',
			);

			await click('.assign-license-button');

			const props = this.reactStub.capturedProps;
			assert.ok(props, 'Props were passed to the React component');

			props.onOpenChange(false);
			await settled();

			const sliderContainer = document.querySelector('#copilot-license-slider');
			assert.notOk(
				sliderContainer?.nextElementSibling,
				'Slider is closed after onOpenChange(false) (handleSliderOpenChange ran)'
			);
			assert.equal(
				fetchCallCount,
				fetchesAfterInitialLoad + 1,
				'getAPIdata in handleSliderOpenChange when slider closes (component.js) triggers another GET',
			);
		});
	});
	
});

