import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { settled } from '@ember/test-helpers';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { REACT_COMPONENTS_MAP } from 'freshservice/constants/react/render-component-map';
import workspaceData from 'freshservice/mirage/fixtures/workspaces/edit';
import AdvancedTimeEntriesPage from 'freshservice/tests/pages/components/app-components/tcpr-common/advanced-time-entries';

const TEST_USER = {
  scoped_privileges: {
    0: ['view_time_entries', 'edit_time_entries'],
    1: [],
    2: [],
    3: [],
  },
};

module('Integration | Component | app-components/tcpr-common/advanced-time-entries', function(hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function() {
    this.sinon = getSinonContext();
    stubCurrentUser(TEST_USER);

    this.store = this.owner.lookup('service:store');
    this.store.pushPayload({ workspace: [workspaceData[0].workspace] });

    this.evalStub = this.sinon.stub(window, 'eval');
    this.reactRefreshStub = {
      default: {
        injectIntoGlobalHook: this.sinon.stub()
      }
    };
    this.remoteEntryStub = {
      get: this.sinon.stub().resolves(() => {
        return {
          default: () => {}
        }
      }),
      init: this.sinon.stub().resolves()
    };

    this.evalStub.callsFake((args) => {
      if (args.includes('remoteEntry')) {
          return this.remoteEntryStub;
      } else if (args.includes('@react-refresh')) {
          return Promise.resolve(this.reactRefreshStub);
      }
    });
  });

  hooks.afterEach(function() {
    this.store.unloadAll('workspace');
    this.evalStub.restore();
  });

  async function renderComponent() {
    const ticketModel = this.store.createRecord('ticket', {id: 11, workspaceId: workspaceData[0].workspace.id })
    this.set('module', 'tickets');
    this.set('model', ticketModel);
    this.set('permissions', {
      show: true,
      edit: () => {},
      disableActions: false,
      scopedView: true,
      scopedEdit: true,
    });
    this.set('advancedTimeEntryLoadedCB', () => {});

    await render(hbs`
      <AppComponents::TcprCommon::AdvancedTimeEntries 
        @module={{this.module}}
        @model={{this.model}}
        @permissions={{this.permissions}}
        @componentFullyLoadedCB = {{this.advancedTimeEntryLoadedCB}}
      />
    `);
  }

  test('it renders with loading state initially', async function(assert) {
    await renderComponent.bind(this)();
    
    assert.ok(AdvancedTimeEntriesPage.shimmerPresent, 'Loading state is shown initially');
    
    const selectorId = REACT_COMPONENTS_MAP['time_entries_widget'].selectorId;
    assert.equal(
      document.getElementById(selectorId).style.display, 
      'none', 
      'React component container is hidden initially'
    );
  });

  test('it shows React component and hides loader when component mounts', async function(assert) {
    await renderComponent.bind(this)();

    const channel = new MessageChannel();
    const selectorId = REACT_COMPONENTS_MAP['time_entries_widget'].selectorId;

    const event = new MessageEvent('message', {
      data: { type: 'fs-react-mfe-host-main-init', domElementSelectorId: `#${selectorId}` },
      ports: [channel.port2]
    });

    await window.dispatchEvent(event);

    await channel.port1.postMessage({
      action: 'componentMounted',
      payload: { message: 'Component Mounted', domElementSelectorId: `#${selectorId}` },
    });

    await settled();

    await channel.port1.postMessage({
      action: 'componentFullyLoaded',
      payload: { message: 'Component Fully Loaded', domElementSelectorId: `#${selectorId}` },
    });

    await settled();

    assert.notOk(AdvancedTimeEntriesPage.shimmerPresent, 'Loading state is hidden after component mounts');

    assert.equal(
      document.getElementById(selectorId).style.display, 
      'block', 
      'React component container is visible after component mounts'
    );
  });
});
