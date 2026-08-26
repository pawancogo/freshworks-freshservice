import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import Service from '@ember/service';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties, set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	setupSinonSandbox
} from 'freshservice/tests/lib/sinon-context';
import sinon from 'sinon';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import FreddyBanner from 'freshservice/tests/pages/components/module-tickets/post-incident-report/form/freddy-banner';
import { FREDDY_STATES } from 'freshservice/constants/post-incident-report';

class MockSocketPIRFormRTS extends Service {
	callback = null;
	isConnected = true;
	getTracerIndex() {
		return '1';
	}
	getChannelName() {
		return 'fs_ticket_update';
	}
	initializeRTSConnection(ticketDisplayId, options = {}) {
		if (options?.callback) {
			this.callback = options?.callback;
		}
	}
	subscribeChannels() {}
	closeRTSConnection() {}
	removePIRCallback() {}
	autoRefreshMessageHandler() {
		this.callback?.();
	}
}

module(
	'Integration | Component | module-tickets/details/post-incident-report/form/freddy-banner',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function () {
			this.store = this.owner.lookup('service:store');
			this.owner.register("service:sockets.pir-form-rts", MockSocketPIRFormRTS);
			let ticketMirageModel = this.server.create('ticket', { hierarchy: 1 });
			const ticketModel = await this.store.findRecord(
				'ticket',
				ticketMirageModel.id
			);

			setProperties(this, {
				ticketModel: ticketModel,
				freddyState: 1,
				initRTS: sinon.stub(),
				destroyRTS: sinon.stub(),
				updateState: sinon.stub()
			});
		});

		hooks.after(function () {
			this.owner.destroy('service:store');
			this.owner.unregister('service:sockets.pir-form-rts');
		});

		async function renderComponent() {
			await render(hbs`
      <ModuleTickets::Details::PostIncidentReport::Form::FreddyBanner
        @initRTS={{this.initRTS}}
        @destroyRTS={{this.destroyRTS}}
        @ticketModel={{this.ticketModel}}
        @state={{this.freddyState}}
		@selectedTemplate={{this.selectedTemplate}}
        @updateState={{this.updateState}} />
      `);
		}

		test('freddy generate works', async function (assert) {

			await renderComponent();

			assert.ok(FreddyBanner.generateBtn.isVisible, 'Generate PIR Button is visible after pir status is not_initiated');

			await FreddyBanner.generateBtn.click();

			assert.ok(this.updateState.calledOnceWithExactly(FREDDY_STATES.IN_PROGRESS), 'State transferred to in_progress after the success of generate-summary api');
		});

		test('it should throw error when generate-summary api fails', async function (assert) {
			let failureToastrSpy = spyFlashMessage("danger");

			this.server.post('/api/_/tickets/:ticket_id/post-incident-reports/generate-summary', { errors: [] }, 500);

			await renderComponent();

			await FreddyBanner.generateBtn.click();

			assert.ok(failureToastrSpy.calledOnce, 'Error toastr is called once api throws error');
		});

		test('freddy generate api should add pir template details if selectedTemplate is passed to the component', async function (assert) {
			const template = this.server.create('post-incident-report-template', {id: 1, title: 'pir template', is_related_incident_enabled: true});
			const selectedTemplate = await this.store.findRecord('post-incident-report-template', template.id, {
				adapterOptions: {
					workspaceId: 2
				}
			});

			set(this, 'selectedTemplate', selectedTemplate);

			const CONTEXT_OBJ = {
				regenerate: false,
				context: {
					channel_name: 'fs_ticket_update',
					ti: '1',
					post_incident_report_template_id: '1',
					is_related_incident_enabled: true
				},
				target_lang: 'en'
			};

			sinon.stub(this.ticketModel, 'generatePirSummary').returns({catch: () => {}});

			await renderComponent();

			assert.ok(FreddyBanner.generateBtn.isVisible, 'Generate PIR Button is visible after pir status is not_initiated');

			await FreddyBanner.generateBtn.click();

			assert.ok(this.ticketModel.generatePirSummary.calledOnceWithExactly(CONTEXT_OBJ), 'Context object contains pir template id and is_related_incident_enabled if selectedTemplate is passed');
		});
	}
);
