import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import MSteams from 'freshservice/tests/pages/components/admin/servicebot/msteams';

const MOCK_NOTFICATIONS = [
	{
		name: 'note_added',
		title: 'Note added'
	},
	{
		name: 'reply_added',
		title: 'Reply added'
	}
];

const MOCK_CONFIGS = {
	note_added: true,
	reply_added: false
};

module('Integration | Component | admin/servicebot/notification-configs', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);

	function renderComponent(){
		return render(hbs`
      <Admin::Servicebot::NotificationConfigs
				@title={{this.title}}
				@notificationsList={{this.notificationsList}}
				@onNotificationChange={{this.onNotificationChange}}
				@configs = {{this.configs}}
			/>
		`);
	}

	hooks.beforeEach(function(){
		this.title = 'triggers';
		this.notificationsList = MOCK_NOTFICATIONS;
		this.configs = MOCK_CONFIGS;
		this.onNotificationChange = ()=>{/*do nothing*/}
	})

  test('it should render expected configs title', async function(assert) {
    await renderComponent();
		assert.equal(MSteams.settingsPage.notificationConfigsList[0].title, this.title, 'should render expected configs title');
  });

  test('it should render expected notifications', async function(assert) {
    await renderComponent();
		const expectedTitleArr = this.notificationsList.map(config=>config.title);
		const renderedTitleArr = MSteams.settingsPage.notificationConfigsList[0].configsList.map(config=>config.title);
		assert.deepEqual(renderedTitleArr, expectedTitleArr, 'should render expected notifications');
  });

	test('it should invoke onChange callback when select/unselect notification', async function(assert) {
		const sinon = getSinonContext();
		sinon.stub(this, 'onNotificationChange');
    await renderComponent();
		const config = MSteams.settingsPage.notificationConfigsList[0].configsList[0];
		await config.input.click();
		const eventArg = this.onNotificationChange.getCall(0).args[1];
    assert.ok(this.onNotificationChange.calledWith(this.notificationsList[0].name), 'should invoke respective callback');
		assert.ok(eventArg instanceof Event, 'Event arg should be passed to the callback');
		assert.equal(eventArg.type, 'change', 'Change event should be passed to the callback');
		assert.notOk(config.input.isChecked, 'Should uncheck the config');
  });


});
