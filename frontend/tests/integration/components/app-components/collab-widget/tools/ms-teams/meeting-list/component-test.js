import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitUntil } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import meetingList from 'freshservice/tests/pages/components/app-components/collab-widget/tools/ms-teams/meeting-list';
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Integration | Component | AppComponents | CollabWidget | Tools | MSTeams | MeetingList', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		this.setProperties({
			meetings: [{ meeting_link: "url/meeting", subject: "ticket_subject", delete_access: true }]
		});
	})

	test('Show copy tooltip when click on copy to clipboard', async function (assert) {
		stubCurrentAccount({ temp_features: [], isMultiWorkspaceMode: true });
		await render(
			hbs`<AppComponents::CollabWidget::Tools::MsTeams::MeetingList
						@meetings={{this.meetings}}
						@tool="ms_teams"
						@contextId={{@contextId}}
						@context={{@context}}
					/>`
		);
		assert.equal(meetingList.tooltipContent, this.intl.t('fs.collaborate.collab_widget.meeting.copy_invite'));
		triggerCopySuccess(meetingList.copyClipboard);
		assert.equal(meetingList.tooltipContent, this.intl.t('fs.collaborate.collab_widget.meeting.copied'));
		await meetingList.copyIconMouseLeave();
		await waitUntil(() => {
			return meetingList.tooltipContent == this.intl.t('fs.collaborate.collab_widget.meeting.copy_invite');
			}, { timeout: 1000 })
		assert.equal(meetingList.tooltipContent, this.intl.t('fs.collaborate.collab_widget.meeting.copy_invite'));
	})

})
