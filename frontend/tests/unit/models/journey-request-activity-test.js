import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';
import { run } from '@ember/runloop';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Model | journey-request-activity', function(hooks) {
  setupTest(hooks);
	setupTranslations(hooks);

  hooks.beforeEach(function() {
    this.store = this.owner.lookup('service:store');
  });

  test('it exists', function(assert) {
    let model = this.store.createRecord('journey-request-activity', {});
    assert.ok(model);
  });

  test('basic attributes are set correctly', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      displayId: 123,
      type: 'FORM',
      title: 'Test Activity',
      status: 'IN_PROGRESS',
      state: 'active',
      isMandatory: true,
      groupId: 456
    })); 

    assert.equal(model.displayId, 123, 'displayId is set correctly');
    assert.equal(model.type, 'FORM', 'type is set correctly');
    assert.equal(model.title, 'Test Activity', 'title is set correctly');
    assert.equal(model.status, 'IN_PROGRESS', 'status is set correctly');
    assert.equal(model.state, 'active', 'state is set correctly');
    assert.true(model.isMandatory, 'isMandatory is set correctly');
    assert.equal(model.groupId, 456, 'groupId is set correctly');
  });

  test('statusLabel returns correct label', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      status: 'IN_PROGRESS'
    }));

    assert.ok(model.statusLabel, 'statusLabel is defined');
  });

  test('typeIconLabelInfo returns correct info', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      type: 'FORM'
    }));

    assert.ok(model.typeIconLabelInfo, 'typeIconLabelInfo is defined');
  });

  test('stateStyleInfo returns correct info', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      state: 'OVERDUE'
    }));

    assert.ok(model.stateStyleInfo, 'stateStyleInfo is defined');
  });

  test('formattedCommentInfo returns null for non-skipped/failed status', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      status: 'IN_PROGRESS',
      comments: []
    }));

    assert.equal(model.formattedCommentInfo, null, 'formattedCommentInfo returns null for non-skipped/failed status');
  });

  test('formattedCommentInfo returns correct info for skipped status', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      status: JOURNEY_ENTITY_STATUS_MAP.skipped,
      comment: {
        reason: {
          message: 'Skipped activity',
          code: 'skipped_by_user',
          meta: {
            user: {
              id: 123,
              name: 'Test User'
            }
          }
        }
      }
    }));

    const commentInfo = model.formattedCommentInfo;
    assert.ok(commentInfo, 'formattedCommentInfo is defined');
    assert.true(commentInfo.isSkipped, 'isSkipped is true');
    assert.false(commentInfo.isFailed, 'isFailed is false');
    assert.equal(commentInfo.message, 'Skipped activity', 'message is correct');
    assert.equal(commentInfo.user.name, 'Test User', 'source is correct');
    assert.ok(commentInfo.attr.includes('href'), 'attr contains href');
  });

  test('formattedCommentInfo returns correct info for failed status', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {
      status: JOURNEY_ENTITY_STATUS_MAP.failed,
      comment: {
        reason: {
          message: 'Failed activity',
          code: 'some_error_code',
          meta: {
            user: null
          }
        }
      }
    }));

    const commentInfo = model.formattedCommentInfo;
    assert.ok(commentInfo, 'formattedCommentInfo is defined');
    assert.false(commentInfo.isSkipped, 'isSkipped is false');
    assert.true(commentInfo.isFailed, 'isFailed is true');
    assert.equal(commentInfo.message, 'Failed activity', 'message is correct');
  });

  test('profileLink returns correct URL', function(assert) {
    let model = run(() => this.store.createRecord('journey-request-activity', {}));
    
    const profileUrl = model.profileLink(123);
    assert.ok(profileUrl, 'profileLink returns a URL');
    assert.ok(profileUrl.includes('123'), 'URL includes user ID');
  });
}); 