import { module, test } from 'qunit';
import window from 'ember-window-mock';
import { setModuleDataInLS, getModuleDataFromLS } from 'freshservice/utils/local-storage';

const moduleName = 'testModule';
const dataKey = 'testData';
const validData = { foo: 'bar' };
const unParsableData = 'unParsableData';

module('Unit | Utility | local-storage', function() {
  test('set and get values from LS - setModuleDataInLS/getModuleDataFromLS', function(assert) {
    
    // valid data set and retrieve
    setModuleDataInLS(moduleName, dataKey, validData);

    let LSData = JSON.parse(window.localStorage.getItem(moduleName));

    assert.deepEqual(LSData[dataKey], validData, "Values are set in LS properly");
    assert.deepEqual(getModuleDataFromLS(moduleName, dataKey), validData, "Data corresponding to a key is returned from LS if key is provided");
    assert.deepEqual(getModuleDataFromLS(moduleName), LSData, "Complete module data is returned if key is  not provided");

    // invalid data
    window.localStorage.setItem(moduleName, unParsableData);
    assert.deepEqual(getModuleDataFromLS(moduleName), {}, "empty object is returned if invalid data is present in LS");

    // clenup the storage
    window.localStorage.removeItem(moduleName);
  });
});
