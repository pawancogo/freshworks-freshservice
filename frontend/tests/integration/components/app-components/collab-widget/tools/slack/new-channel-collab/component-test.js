import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import newChannelCollab from 'freshservice/tests/pages/components/app-components/collab-widget/tools/slack/new-channel-collab';
import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const mockFn = sinon.stub()

module(
	'Integration | Component | AppComponents | CollabWidget | Tools | Slack | NewChannelCollab',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		test('Show error when special characters are used in new channe name', async function(assert) {
			this.setProperties({ showSliderLoader: mockFn, toggleView: mockFn });
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::Slack::NewChannelCollab
							@isExpanded={{true}}
							@contextId={{@contextId}}
							@context={{@context}}
							@showSliderLoader={{this.showSliderLoader}}
							@toggleVisiblity={{this.toggleView}}
						/>
					`
			);

			await newChannelCollab.channelNameFill('test@');
			await newChannelCollab.submitButtonClick();

			assert.equal(newChannelCollab.channelErrorText, this.intl.t('fs.collaborate.collab_widget.slack.new_channel_name_error'));
		});

		test('Show error message when channel name already exist', async function(assert) {
			this.server.post('/api/_/collaboration/group', { error_type: 'RESOURCE_ALREADY_EXISTS' }, 409);
			const dangerFlash = spyFlashMessage('danger');

			this.setProperties({ showSliderLoader: mockFn, toggleView: mockFn });
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::Slack::NewChannelCollab
							@isExpanded={{true}}
							@contextId={{@contextId}}
							@context={{@context}}
							@showSliderLoader={{this.showSliderLoader}}
							@toggleVisiblity={{this.toggleView}}
						/>
					`
			);

			await newChannelCollab.channelNameFill('test');
			await newChannelCollab.submitButtonClick();

			assert.equal(dangerFlash.calledWith(this.intl.t('collab_widget.channel_name_error')), true);
		});

		test('Show error message in case of create channel response is incorrect', async function(assert) {
			this.server.post('/api/_/collaboration/group', {}, 200);
			const dangerFlash = spyFlashMessage('danger');

			this.setProperties({ showSliderLoader: mockFn, toggleView: mockFn });
			await render(
				hbs`
						<AppComponents::CollabWidget::Tools::Slack::NewChannelCollab
							@isExpanded={{true}}
							@contextId={{@contextId}}
							@context={{@context}}
							@showSliderLoader={{this.showSliderLoader}}
							@toggleVisiblity={{this.toggleView}}
						/>
					`
			);

			await newChannelCollab.channelNameFill('test');
			await newChannelCollab.submitButtonClick();

			assert.equal(dangerFlash.calledWith(this.intl.t('fs.errors.something_went_wrong')), true);
		});
	})
