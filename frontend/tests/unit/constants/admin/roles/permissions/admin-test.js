import { module, test } from 'qunit';
import { ADMIN } from 'freshservice/constants/admin/roles/permissions/admin';

const buildPermission = () => JSON.parse(JSON.stringify(ADMIN));

const getIndexOfPermission = (permission, id) =>
  Array.isArray(permission) ? permission.findIndex((element) => element.id === id) : -1;

const childIds = (permission) => permission.children[0].children.map((child) => child.id);

const baseAccount = {
  hasFeature: () => false,
  hasTempFeature: () => false,
  hasOrIsOldSandboxAccount: true,
  skipFreddyAddonCheck: false,
  hasFreddyInsightsConfigEnabled: false,
  checklistEnabled: false,
};

module('Unit | Constants | admin/roles/permissions/admin', function () {
  test('adds configure_service_health after configure_alert_management when SAM + D42 + SHM flags enabled', function (assert) {
    const permission = buildPermission();
    const account = {
      ...baseAccount,
      hasFeature: (f) => f === 'software_asset_management',
      hasTempFeature: (f) =>
        f === 'itam_powered_from_device42' || f === 'itom_shm_default_status',
    };

    ADMIN.conditionalPermissions(permission, account, getIndexOfPermission);

    const ids = childIds(permission);
    const alertIdx = ids.indexOf('configure_alert_management');
    const healthIdx = ids.indexOf('configure_service_health');

    assert.ok(healthIdx > -1, 'adds configure_service_health');
    assert.strictEqual(
      healthIdx,
      alertIdx + 1,
      'inserted immediately after configure_alert_management'
    );
  });
});
