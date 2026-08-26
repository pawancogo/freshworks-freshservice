import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';
import { setupTranslations } from "freshservice/tests/lib/intl";

module('Unit | Utils | modules | ams | alert', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks)
  
  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.server.createList("alert", 5);
  })

  hooks.after(function () {
    this.owner.destroy('service:store');
  });

  test('it returns the corresponding data from data object', async function(assert) {

    const alertItem = await this.store.findRecord('alert', 1);
    const attr = 'subject';
    const result = getDataFromAlert(alertItem,attr);
    assert.equal(result, alertItem.get(attr),"data is fetched properly from model");
  });

  test('it returns the corresponding data from data array of objects without index', async function(assert) {

    const alertItems = await this.store.findAll('alert');
    const attr = 'incidentId';
    const result = getDataFromAlert(alertItems,attr);
    assert.equal(result, alertItems.objectAt(0).get(attr),"data is fetched properly from model");
  });

  test('it returns the corresponding data from data array of objects with index', async function(assert) {

    const alertItems = await this.store.findAll('alert');
    const attr = 'metricName';
    const result = getDataFromAlert(alertItems,attr,3);
    assert.equal(result, alertItems.objectAt(3).get(attr),"data is fetched properly from model");
  });

});