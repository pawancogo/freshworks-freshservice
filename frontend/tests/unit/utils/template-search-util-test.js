import { module, test } from 'qunit';
import { searchTemplates } from 'freshservice/utils/template-search-util';
import { TEMPLATE_SEARCH_STRATEGIES } from 'freshservice/constants/template-search-strategies';

module('Unit | Utility | template-search-util', function () {

  const mockTemplateOptions = {
    options: [
      {
        groupName: 'Amazon Client',
        workspace: { id: 2, name: 'Amazon Client' },
        options: [
          { id: 1, name: 'Hardware Request' },
          { id: 2, name: 'Software Request' }
        ]
      },
      {
        groupName: 'Microsoft Client',
        workspace: { id: 3, name: 'Microsoft Client' },
        options: [
          { id: 3, name: 'Access Request' },
          { id: 4, name: 'Hardware Setup' }
        ]
      }
    ]
  };

  test('should return empty array for no matches - SEARCH_BY_TEMPLATE_NAME', function (assert) {
		const result = searchTemplates(
      TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_TEMPLATE_NAME,
      'NonExistent',
      mockTemplateOptions
    );

    assert.equal(result.length, 0, 'Should return no groups for non-matching search');
  });

  test('should search by template name - SEARCH_BY_TEMPLATE_NAME', function (assert) {
    const result = searchTemplates(
      TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_TEMPLATE_NAME,
      'Amazon',
      mockTemplateOptions
    );

    // With template name only strategy, "Amazon" should not match any template names
    assert.equal(result.length, 0, 'Should return no results when searching by template name strategy');
  });

  test('should search by client and template name - SEARCH_BY_WORKSPACE_AND_TEMPLATE_NAME', function (assert) {
    const result = searchTemplates(
      TEMPLATE_SEARCH_STRATEGIES.SEARCH_BY_WORKSPACE_AND_TEMPLATE_NAME,
      'Amazon',
      mockTemplateOptions
    );

    // With client and template name strategy, "Amazon" should match client name
    assert.equal(result.length, 1, 'Should return 1 group when searching by client and template name strategy');
    assert.equal(result[0].groupName, 'Amazon Client', 'Should match client name');
    assert.equal(result[0].options.length, 2, 'Should show all templates for matched client');
  });

  test('searching should default to template name strategy for unknown strategy', function (assert) {
    const result = searchTemplates('unknown_strategy', 'Hardware', mockTemplateOptions);

    // Should default to template name only strategy
    assert.equal(result.length, 2, 'Should return 2 groups with default strategy');
    assert.equal(result[0].options[0].name, 'Hardware Request', 'Should use template name strategy as default');
  });

});
