import { module, test } from 'qunit';
import { SOLUTION } from 'freshservice/constants/admin/roles/permissions/solutions';

const buildPermission = () => JSON.parse(JSON.stringify(SOLUTION));

const childIds = permission => permission.children[0].children.map(child => child.id);

module('Unit | Constants | admin/roles/permissions/solutions', function() {
  test('adds article template privileges when flag enabled', function(assert) {
    const permission = buildPermission();
    const account = {
      hasFeature: () => false,
      hasTempFeature: flag => flag === 'mee_article_templates',
      isSAGeneratorEnabled: false
    };

    SOLUTION.conditionalPermissions(permission, account);

    const ids = childIds(permission);
    assert.ok(ids.includes('publish_article_template'), 'adds publish_article_template');
    assert.ok(ids.includes('delete_article_template'), 'adds delete_article_template');
  });

  test('does not add article template privileges when flag disabled', function(assert) {
    const permission = buildPermission();
    const account = {
      hasFeature: () => false,
      hasTempFeature: () => false,
      isSAGeneratorEnabled: false
    };

    SOLUTION.conditionalPermissions(permission, account);

    const ids = childIds(permission);
    assert.notOk(ids.includes('publish_article_template'), 'does not add publish_article_template');
    assert.notOk(ids.includes('delete_article_template'), 'does not add delete_article_template');
  });

  test('adds solution article generator privilege when enabled', function(assert) {
    const permission = buildPermission();
    const account = {
      hasFeature: () => false,
      hasTempFeature: () => false,
      isSAGeneratorEnabled: true
    };

    SOLUTION.conditionalPermissions(permission, account);

    const ids = childIds(permission);
    assert.ok(ids.includes('solution_article_generator'), 'adds solution_article_generator');
  });

  test('adds all conditional privileges when both flags enabled', function(assert) {
    const permission = buildPermission();
    const account = {
      hasFeature: () => false,
      hasTempFeature: flag => flag === 'mee_article_templates',
      isSAGeneratorEnabled: true
    };

    SOLUTION.conditionalPermissions(permission, account);

    const ids = childIds(permission);
    assert.ok(ids.includes('solution_article_generator'), 'adds solution_article_generator');
    assert.ok(ids.includes('publish_article_template'), 'adds publish_article_template');
    assert.ok(ids.includes('delete_article_template'), 'adds delete_article_template');
  });
});
