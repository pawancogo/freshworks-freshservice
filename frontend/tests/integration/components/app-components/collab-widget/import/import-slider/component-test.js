import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import importSlider from 'freshservice/tests/pages/components/app-components/collab-widget/import/import-slider';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";

module(
	'Integration | Component | AppComponents | CollabWidget | Import | ImportSlider',
	function (hooks) {
		setupRenderingTest(hooks);
		setupMirage(hooks);
		setupTranslations(hooks);
		setupSinonSandbox(hooks);

		hooks.beforeEach(async function (assert) {
			this.closeModal = function() {
				assert.ok('close modal called')
			};
			this.setProperties({
				context: 'tickets',
				contextId: '10',
				thread: {id: 123}
			});
		});

		test('Should show New Version Admin Content if the user is Admin and the teams version is < 4', async function (assert) {
			stubCurrentUser({
				privileges: ['admin_tasks']
			});
			await render(
				hbs`<AppComponents::CollabWidget::Import::ImportSlider
							@tool="ms_teams"
							@isVisible={{true}}
							@contextId={{this.contextId}}
							@context={{this.context}}
							@isAuthRequired={{false}}
							@isVersionSupported={{false}}
						/>`
			);

			assert.equal(importSlider.importNewVersionAdminContent, this.intl.t('fs.collaborate.collab_widget.import.new_version_admin'), 'New Version content for Admin is shown');
		});

		test('Should show New Version User Content if the user is not Admin and the teams version is < 4', async function (assert) {
			stubCurrentUser({
				isAdmin: false
			});
			await render(
				hbs`<AppComponents::CollabWidget::Import::ImportSlider
							@tool="ms_teams"
							@isVisible={{true}}
							@contextId={{this.contextId}}
							@context={{this.context}}
							@isAuthRequired={{false}}
							@isVersionSupported={{false}}
						/>`
			);

			assert.equal(importSlider.importNewVersionUserContent, this.intl.t('fs.collaborate.collab_widget.import.new_version_user'), 'New Version content for User is shown');
		});

		test('Should show no access warning if get thread conversations API is failed', async function (assert) {
			this.server.get('/api/_/collaboration/:id/conversations', { error_type: 'FORBIDDEN' }, 403);
			await render(
				hbs`<AppComponents::CollabWidget::Import::ImportSlider
							@tool="ms_teams"
							@isVisible={{true}}
							@contextId={{this.contextId}}
							@context={{this.context}}
							@isAuthRequired={{false}}
							@isVersionSupported={{true}}
							@thread={{this.thread}}
						/>`
			);

			await assert.equal(importSlider.importAccessDenied, this.intl.t('fs.collaborate.collab_widget.import.access_denied'), 'Access Denied content for User is shown');
		});

		test('Should show no messages content if there are no thread replies from get thread conversations API', async function (assert) {
			this.server.get('/api/_/collaboration/:id/conversations', { data: { items: [] } }, 200);
			await render(
				hbs`<AppComponents::CollabWidget::Import::ImportSlider
							@tool="ms_teams"
							@isVisible={{true}}
							@contextId={{this.contextId}}
							@context={{this.context}}
							@isAuthRequired={{false}}
							@isVersionSupported={{true}}
							@thread={{this.thread}}
						/>`
			);

			await assert.equal(importSlider.noThreadRepliesContent, this.intl.t('fs.collaborate.collab_widget.import.no_messages'), 'No Messages content is shown');
		});
	}
);
