import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { SharepointLogs, SharepointLog } from 'freshservice/Class/federated-search/sharepoint-logs';
import MOCK_SYNC_HISTORIES from 'freshservice/mirage/fixtures/sync-history';
import TimeUtil from 'freshservice/utils/time-util';

module('Unit | Class | sharepoint-logs', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(async function() {
	this.dateTimeFormats = this.owner.lookup('service:dateTimeFormats');
	this.moment = this.owner.lookup('service:moment');
	this.moment.setLocale('en');
  });

  test('it should return expected log values', function(assert) {
    this.syncHistories = MOCK_SYNC_HISTORIES.sync_history; //contains 4 histories
		this.logs = new SharepointLogs(this, this.syncHistories);
		assert.equal(this.logs[0].details, '-', 'should return "-" for empty details');
		assert.equal(this.logs[0].id, this.syncHistories[0].id, 'should return expected id');
		assert.equal(this.logs[0].startTime, TimeUtil.getAbsoluteDateTextWithoutSecs(this.syncHistories[0].start_time, this.moment, this.dateTimeFormats), 'should return correct start time');
		assert.equal(this.logs[0].docsAdded, this.syncHistories[0].docs_added, 'should return expected docs added count');
		assert.equal(this.logs[0].docsDeleted, this.syncHistories[0].docs_deleted, 'should return expected docs deleted count');
		assert.equal(this.logs[0].docsModified, this.syncHistories[0].docs_modified, 'should return expected docs modified count');
		assert.equal(this.logs[0].docsFailed, this.syncHistories[0].docs_failed, 'should return expected docs failed count');
		assert.equal(this.logs[0].status, this.syncHistories[0].status, 'should return expected status');
	});

	test('it should return expected log values for last sync', function(assert) {
	    this.lastSync = MOCK_SYNC_HISTORIES.meta.last_sync; //contains 4 histories
		this.log = new SharepointLog(this, this.lastSync);
		assert.equal(this.log.details, '-', 'should return "-" for empty details');
		assert.equal(this.log.id, this.lastSync.id, 'should return expected id');
		assert.equal(this.log.startTime, TimeUtil.getAbsoluteDateTextWithoutSecs(this.lastSync.start_time, this.moment, this.dateTimeFormats), 'should return correct start time');
		assert.equal(this.log.docsAdded, this.lastSync.docs_added, 'should return expected docs added count');
		assert.equal(this.log.docsDeleted, this.lastSync.docs_deleted, 'should return expected docs deleted count');
		assert.equal(this.log.docsModified, this.lastSync.docs_modified, 'should return expected docs modified count');
		assert.equal(this.log.docsFailed, this.lastSync.docs_failed, 'should return expected docs failed count');
		assert.equal(this.log.status, this.lastSync.status, 'should return expected status');
	});
});
