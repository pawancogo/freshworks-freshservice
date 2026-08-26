import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import hbs from 'htmlbars-inline-precompile';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import usersChannelConfig from 'freshservice/tests/pages/components/admin/servicebot/settings/controlled-rollout/users-channel-config';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import Service from '@ember/service';
import sinon from 'sinon';

module(
    'Integration | Component | admin/servicebot/settings-page/controlled-rollout/channel-fields',
    function (hooks) {
        setupRenderingTest(hooks);
        setupTranslations(hooks);
        setupMirage(hooks);
        setupSinonSandbox(hooks);

        hooks.beforeEach(function () {
          
            this.model = {
                selectedTeam: {},
                channelName: ''
            }
            this.appName = 'msteams';
            this.onTeamChange = () => {/*do nothing */};
            this.onChangeChannelName = () => {/*do nothing */};
        });

        async function renderComponent() {
            await render(hbs`
                <Admin::Servicebot::SettingsPage::ControlledRollout::ChannelFields
                    @model={{this.model}}
                    @appName={{this.appName}}
                    @showteamErrorMessage={{this.showteamErrorMessage}}
                    @showChannelErrorMessage={{this.showChannelErrorMessage}}
                    @onTeamChange={{this.onTeamChange}}
                    @onChangeChannelName={{this.onChangeChannelName}}
                />`)
            }

        test('it renders the channel name field properly', async function (assert) {
            this.appName = 'msteams';
            await renderComponent();

            assert.ok( usersChannelConfig.channelFields.channelName.isVisible, 'Channel name input field is rendered' ); 
            assert.ok( usersChannelConfig.channelFields.teams.isVisible, 'Team field is rendered' );  
        });

        test('Should triggers callback actions when channel fields are updated', async function (assert) {
            const sinon = getSinonContext();
            this.appName = 'msteams';
            sinon.stub(this, 'onChangeChannelName');
            sinon.stub(this, 'onTeamChange');
            await renderComponent();

            await usersChannelConfig.channelFields.channelName.fillIn('freshservice_mee');
            assert.ok(this.onChangeChannelName.calledOnce, 'Callback function executed on channel name change');

            await selectChoose(usersChannelConfig.channelFields.teams.dropdown, 'Quality Assurance');
            assert.ok(this.onTeamChange.calledOnce, 'Callback function executed on channel name change');
        });

        test('It should throws an error message on teams-group-parent API failure', async function (assert) {
            const dangerFlash = spyFlashMessage('danger');
            this.server.get('/api/_/collaboration/group-parents', {}, 500);

            this.appName = 'msteams';

            await renderComponent();
            assert.ok(dangerFlash.calledOnceWithExactly(this.intl.t('fs.errors.something_went_wrong')), 'It throws an error message');	
        });
        
        test('It should throws an error message on based on the error code', async function (assert) {
           this.fetchStub = sinon.stub();
            const rejectedPromise = Promise.reject({
                message: 'Error',
                status: 417
            });
            
            // eslint-disable-next-line ember/no-classic-classes
            this.owner.register('service:fetch', Service.extend({ request: this.fetchStub }));
            const dangerFlash = spyFlashMessage('danger');
            this.fetchStub.withArgs('collaboration/group-parents?tool=ms_teams').returns(rejectedPromise);
            this.appName = 'msteams';

            await renderComponent();
            assert.ok(dangerFlash.calledOnceWithExactly(this.intl.t('fs.servicebot.controlled_rollout.user_channel_config.teams_loading_msg')), 'It throws proper error message');	
        });
    }
);
