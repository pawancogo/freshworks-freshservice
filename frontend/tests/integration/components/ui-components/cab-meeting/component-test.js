import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { render, triggerEvent } from '@ember/test-helpers';
import { clickTrigger as basicDropdownClickTrigger } from 'ember-basic-dropdown/test-support/helpers';

// stubs & setups
import { setupRenderingTest } from 'ember-qunit';
import { setupWindowMock } from 'ember-window-mock';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import CABMeeting from 'freshservice/tests/pages/components/ui-components/cab-meeting';

async function renderComponent() {
  await render(hbs`
    <UiComponents::CabMeeting 
      @moduleName={{this.moduleName}} 
      @parentModel={{this.parentModel}}
    />`
  );
}

async function getComponentProps(store, config = {}) {
  return {
    moduleName: 'change',
    ...config
  }
}

module('Integration | Component | ui-components/cab-meeting', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);
  setupWindowMock(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
  });

  test('Should render cab meeting section', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();
    
    assert.ok(CABMeeting.entitiesNavigationVisible);
    assert.ok(CABMeeting.goToPrevEntityVisible);
    assert.ok(CABMeeting.goToNextEntityVisible);
    assert.ok(CABMeeting.goToCalendarVisible);
    assert.ok(CABMeeting.addCommentVisible);
    assert.ok(CABMeeting.exitMeetingVisible);
    assert.ok(CABMeeting.endMeetingVisible);
  });

  test('Should show tooltip', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();
    await basicDropdownClickTrigger('.entities-navigation');
    await triggerEvent(document.querySelectorAll('.basic-dropdown-item')[1], 'mouseenter');
    assert.ok(document.querySelector('.tippy-content'));
  });

  test('Should be able to add comment', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.addComment();
    assert.ok(CABMeeting.commentModalVisible);
    await CABMeeting.fillComment('test');
    await CABMeeting.saveComment();
  });

  test('Should send comments key with empty string in request body when request body is not having comments key', async function(assert) {
    let capturedBody;
    this.server.put('/api/_/cab_meetings/:meeting_id/save_agenda_comment', (schema, request) => {
      capturedBody = JSON.parse(request.requestBody);
      return { success: true, message: 'update_success' };
    });

    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.addComment();
    await CABMeeting.saveComment();
    assert.strictEqual(capturedBody.comments, '', 'request body includes comments with filled value');
  });
  
  test('Should throw error when adding comment', async function(assert) {
    let dangerFlash = spyFlashMessage('danger');

    this.server.put('/api/_/cab_meetings/:meeting_id/save_agenda_comment', {}, 500);

    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.addComment();
    await CABMeeting.fillComment('test');
    await CABMeeting.saveComment();

    assert.ok(dangerFlash.calledOnce);
  });

  test('Should cancel add comment', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.addComment();
    await CABMeeting.cancelComment();
    assert.notOk(CABMeeting.commentModalVisible);
  });

  test('Should be able to send summary', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.endMeeting();
    assert.ok(CABMeeting.endMeetingModalVisible);
    await CABMeeting.endMeetingSendSummary();

    assert.ok(CABMeeting.summaryModalVisible);
    await CABMeeting.sendSummary();
  });

  test('Should skip send summary', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.endMeeting();
    await CABMeeting.skipSummary();

    assert.notOk(CABMeeting.endMeetingModalVisible);
  });

  test('Should cancel send summary', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.endMeeting();
    await CABMeeting.endMeetingSendSummary();
    await CABMeeting.cancelSummary();

    assert.notOk(CABMeeting.summaryModalVisible);
  });

  test('Should cancel end meeting', async function(assert) {
    setProperties(this, await getComponentProps(this.store, {
      parentModel: this.server.create('change')
    }));

    await renderComponent();

    await CABMeeting.endMeeting();
    await CABMeeting.cancelEndMeeting();

    assert.notOk(CABMeeting.endMeetingModalVisible);
  });
});
