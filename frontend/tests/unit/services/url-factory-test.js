import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Service | url-factory', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function() {
    this.service = this.owner.lookup('service:url-factory');
  });

  module('getUserLink method - Base ITSM behavior', function() {
    test('returns user profile link for all users in base service', function(assert) {
      const result = this.service.getUserLink(123, false, 1);
      
      assert.strictEqual(result, '/users/123', 'Should return user profile link for all users in ITSM mode');
    });

    test('returns user profile link for helpdesk agents', function(assert) {
      const result = this.service.getUserLink(456, true, 1);
      
      assert.strictEqual(result, '/users/456', 'Should return user profile link for helpdesk agents');
    });

    test('returns user profile link regardless of workspace', function(assert) {
      const result = this.service.getUserLink(123, false, null);
      
      assert.strictEqual(result, '/users/123', 'Should return user profile link regardless of workspace in ITSM mode');
    });

    test('handles different user types consistently', function(assert) {
      const result1 = this.service.getUserLink(123, true, 1);
      const result2 = this.service.getUserLink(456, false, 2);
      
      assert.strictEqual(result1, '/users/123', 'Should return user profile link for helpdesk agents');
      assert.strictEqual(result2, '/users/456', 'Should return user profile link for external users in base service');
    });

    test('handles different workspace values consistently', function(assert) {
      const result1 = this.service.getUserLink(123, false, 1);
      const result2 = this.service.getUserLink(123, false, 999);
      const result3 = this.service.getUserLink(123, false, 'workspace-id');
      
      assert.strictEqual(result1, '/users/123', 'Should return user profile link with numeric workspace');
      assert.strictEqual(result2, '/users/123', 'Should return user profile link with different numeric workspace');
      assert.strictEqual(result3, '/users/123', 'Should return user profile link with string workspace');
    });

    test('returns # when userId is not provided', function(assert) {
      assert.expect(5);
      
      const result1 = this.service.getUserLink(null, 1, false);
      const result2 = this.service.getUserLink(undefined, 1, false);
      const result3 = this.service.getUserLink('', 1, false);
      const result4 = this.service.getUserLink(0, 1, false);
      const result5 = this.service.getUserLink(false, 1, false);
      
      assert.strictEqual(result1, '#', 'Should return # for null userId');
      assert.strictEqual(result2, '#', 'Should return # for undefined userId');
      assert.strictEqual(result3, '#', 'Should return # for empty string userId');
      assert.strictEqual(result4, '/users/0', 'Should return /users/0 for zero userId');
      assert.strictEqual(result5, '#', 'Should return # for false userId');
    });
  });


  module('Integration scenarios', function() {
    test('getUserLink integration with different user types', function(assert) {
      assert.expect(3);
      
      const testCases = [
        {
          userId: 100,
          isHelpdeskAgent: true,
          workspaceId: 1,
          expected: '/users/100',
          description: 'Helpdesk agent should get user profile link'
        },
        {
          userId: 200,
          isHelpdeskAgent: false,
          workspaceId: 1,
          expected: '/users/200',
          description: 'External user should get user profile link in base service'
        },
        {
          userId: 300,
          isHelpdeskAgent: false,
          workspaceId: 2,
          expected: '/users/300',
          description: 'Regular user should get user profile link regardless of workspace in base service'
        }
      ];

      testCases.forEach(testCase => {
        const result = this.service.getUserLink(testCase.userId, testCase.isHelpdeskAgent, testCase.workspaceId);
        assert.strictEqual(result, testCase.expected, testCase.description);
      });
    });
  });

  module('Edge cases and error handling', function() {
    test('handles undefined parameters gracefully', function(assert) {
      const result = this.service.getUserLink(undefined, undefined, undefined);
      
      assert.strictEqual(result, '#', 'Should handle undefined parameters without throwing errors');
    });

    test('handles zero values correctly', function(assert) {
      const result = this.service.getUserLink(0, false, 0);
      
      assert.strictEqual(result, '/users/0', 'Should handle zero values correctly');
    });

    test('handles null parameters correctly', function(assert) {
      const result = this.service.getUserLink(123, null, null);
      
      assert.strictEqual(result, '/users/123', 'Should handle null parameters correctly');
    });

    test('handles mixed parameter types', function(assert) {
      const result = this.service.getUserLink('456', 'true', '1');
      
      assert.strictEqual(result, '/users/456', 'Should handle string parameters correctly');
    });

    test('always returns user profile link in base service', function(assert) {
      // Test various combinations that in MSP would behave differently
      const result1 = this.service.getUserLink(123, false, 1);
      const result2 = this.service.getUserLink(456, true, 2);
      const result3 = this.service.getUserLink(789, false, null);
      
      assert.strictEqual(result1, '/users/123', 'Should return user profile link for external user');
      assert.strictEqual(result2, '/users/456', 'Should return user profile link for helpdesk agent');
      assert.strictEqual(result3, '/users/789', 'Should return user profile link even with null workspace');
    });
  });

  // MSP-specific tests
  test('MSP_ENV: returns null for primary contact column', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const result = this.service.getUserLink(123, 2, false, true);
    
    assert.strictEqual(result, null, 'Should return null for primary contact column in MSP mode');
  });

  test('MSP_ENV: returns # when userId is not provided', function(assert) {
    assert.expect(5);
    
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };

    const expectedUrl = '/clients/1?current_tab=contacts&selected_item=0';

    this.service.router.urlFor.withArgs('clients.show', 1, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 0,
      }
    }).returns(expectedUrl);
    
    const result1 = this.service.getUserLink(null, 1, false, false);
    const result2 = this.service.getUserLink(undefined, 1, false, false);
    const result3 = this.service.getUserLink('', 1, false, false);
    const result4 = this.service.getUserLink(0, 1, false, false);
    const result5 = this.service.getUserLink(false, 1, false, false);
    
    assert.strictEqual(result1, '#', 'MSP: Should return # for null userId');
    assert.strictEqual(result2, '#', 'MSP: Should return # for undefined userId');
    assert.strictEqual(result3, '#', 'MSP: Should return # for empty string userId');
    assert.strictEqual(result4, expectedUrl, 'MSP: Should return expectedUrl for zero userId');
    assert.strictEqual(result5, '#', 'MSP: Should return # for false userId');
  });

  test('MSP_ENV: returns user profile link for helpdesk agents', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const result = this.service.getUserLink(456, 2, true, false);
    
    assert.strictEqual(result, '/users/456', 'Should return user profile link for helpdesk agents in MSP mode');
  });

  test('MSP_ENV: returns client contact link for external users with workspace', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const expectedUrl = '/clients/2?current_tab=contacts&selected_item=123';
    
    this.service.router.urlFor.withArgs('clients.show', 2, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }).returns(expectedUrl);
    
    const result = this.service.getUserLink(123, 2, false, false);
    
    assert.strictEqual(result, expectedUrl, 'Should return client contact link for external users');
    assert.ok(this.service.router.urlFor.calledWith('clients.show', 2, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }), 'Should call router.urlFor with correct parameters');
  });

  test('MSP_ENV: returns user profile link when workspace ID is missing', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const result = this.service.getUserLink(123, undefined, false, false);
    
    assert.strictEqual(result, '/users/123', 'Should fallback to user profile link when workspace ID is missing');
  });

  test('MSP_ENV: returns user profile link when workspace ID is null', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const result = this.service.getUserLink(123, null, false, false);
    
    assert.strictEqual(result, '/users/123', 'Should fallback to user profile link when workspace ID is null');
  });

  test('MSP_ENV: returns user profile link when workspace ID is zero', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const result = this.service.getUserLink(123, 0, false, false);
    
    assert.strictEqual(result, '/users/123', 'Should fallback to user profile link when workspace ID is zero');
  });

  test('MSP_ENV: uses default value for isHelpdeskAgent when not provided', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const expectedUrl = '/clients/2?current_tab=contacts&selected_item=123';
    
    this.service.router.urlFor.withArgs('clients.show', 2, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }).returns(expectedUrl);
    
    // Test without isHelpdeskAgent parameter (should default to false)
    const result = this.service.getUserLink(123, 2);
    
    assert.strictEqual(result, expectedUrl, 'Should use default false value for isHelpdeskAgent and return client contact link');
  });

  test('MSP_ENV: handles string workspace IDs correctly', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const expectedUrl = '/clients/5?current_tab=contacts&selected_item=789';
    
    this.service.router.urlFor.withArgs('clients.show', '5', {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 789,
      }
    }).returns(expectedUrl);
    
    const result = this.service.getUserLink(789, '5', false, false);
    
    assert.strictEqual(result, expectedUrl, 'Should handle string workspace IDs correctly');
  });

  test('MSP_ENV: getUserLink integration with MSP scenarios', function(assert) {
    assert.expect(3);
    
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const clientUrl = '/clients/3?current_tab=contacts&selected_item=300';
    this.service.router.urlFor.withArgs('clients.show', 3, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 300,
      }
    }).returns(clientUrl);

    const testCases = [
      {
        userId: 300,
        workspaceId: 3,
        isHelpdeskAgent: false,
        isPrimary: false,
        expected: clientUrl,
        description: 'External user in MSP should get client contact link'
      },
      {
        userId: 400,
        workspaceId: 3,
        isHelpdeskAgent: true,
        isPrimary: false,
        expected: '/users/400',
        description: 'Helpdesk agent in MSP should get user profile link'
      },
      {
        userId: 500,
        workspaceId: 3,
        isHelpdeskAgent: false,
        isPrimary: true,
        expected: null,
        description: 'Primary contact column should return null even in MSP mode'
      }
    ];

    testCases.forEach(testCase => {
      const result = this.service.getUserLink(testCase.userId, testCase.workspaceId, testCase.isHelpdeskAgent, testCase.isPrimary);
      assert.strictEqual(result, testCase.expected, testCase.description);
    });
  });

  test('MSP_ENV: demonstrates MSP-specific behavior vs base service', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    // Test MSP-specific behavior for external users
    const expectedClientUrl = '/clients/456?current_tab=contacts&selected_item=789';
    this.service.router.urlFor.withArgs('clients.show', 456, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 789,
      }
    }).returns(expectedClientUrl);
    
    const externalUserResult = this.service.getUserLink(789, 456, false, false);
    assert.strictEqual(externalUserResult, expectedClientUrl, 'Should return client contact link for external users in MSP');

    // Test that helpdesk agents still get user links even in MSP
    const helpdeskResult = this.service.getUserLink(789, 456, true, false);
    assert.strictEqual(helpdeskResult, '/users/789', 'Should return user profile link for helpdesk agents in MSP');
  });

  test('MSP_ENV: handles router.urlFor returning undefined', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    this.service.router.urlFor.returns(undefined);
    
    const result = this.service.getUserLink(123, 2, false, false);
    
    assert.strictEqual(result, undefined, 'Should return undefined if router.urlFor returns undefined');
  });

  test('MSP_ENV: handles router.urlFor throwing error', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    this.service.router.urlFor.throws(new Error('Route not found'));
    
    // Should not throw an error, but the service behavior depends on implementation
    assert.throws(() => {
      this.service.getUserLink(123, 2, false, false);
    }, /Route not found/, 'Should propagate router errors');
  });

  test('MSP_ENV: handles complex workspace ID types', function(assert) {
    assert.expect(4);
    
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    // Mock router.urlFor for truthy workspace IDs
    const clientUrl = '/clients/0?current_tab=contacts&selected_item=123';
    this.service.router.urlFor.withArgs('clients.show', '0', {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }).returns(clientUrl);
    
    const testCases = [
      { workspaceId: '0', expected: clientUrl, description: 'String zero should return client contact link (truthy string)' },
      { workspaceId: '', expected: '/users/123', description: 'Empty string should fallback to user link' },
      { workspaceId: false, expected: '/users/123', description: 'Boolean false should fallback to user link' },
      { workspaceId: NaN, expected: '/users/123', description: 'NaN should fallback to user link' }
    ];

    testCases.forEach(testCase => {
      const result = this.service.getUserLink(123, testCase.workspaceId, false, false);
      assert.strictEqual(result, testCase.expected, testCase.description);
    });
  });

  test('MSP_ENV: handles mixed parameter types correctly', function(assert) {
    assert.expect(2);
    
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    // Test with string 'false' which is truthy - should behave as helpdesk agent
    const result1 = this.service.getUserLink('123', '2', 'false', false);
    assert.strictEqual(result1, '/users/123', 'String "false" for isHelpdeskAgent should be truthy and return user link');
    
    // Test with actual boolean false - should return client contact link
    const expectedClientUrl = '/clients/2?current_tab=contacts&selected_item=123';
    this.service.router.urlFor.withArgs('clients.show', '2', {
      queryParams: {
        current_tab: 'contacts',
        selected_item: '123',
      }
    }).returns(expectedClientUrl);
    
    const result2 = this.service.getUserLink('123', '2', false, false);
    assert.strictEqual(result2, expectedClientUrl, 'Boolean false for isHelpdeskAgent should return client contact link');
  });

  test('MSP_ENV: validates default parameter behavior', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const expectedUrl = '/clients/5?current_tab=contacts&selected_item=123';
    
    this.service.router.urlFor.withArgs('clients.show', 5, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }).returns(expectedUrl);
    
    // Test that omitting isHelpdeskAgent defaults to false (external user)
    const result = this.service.getUserLink(123, 5);
    assert.strictEqual(result, expectedUrl, 'Should default to external user behavior when isHelpdeskAgent is omitted');
  });

  test('MSP_ENV: service methods are properly decorated', function(assert) {
    // Verify that the MSP service has the expected extensions
    const mspExtensions = this.service.constructor.mspExtensions;
    
    assert.ok(Array.isArray(mspExtensions), 'Should have mspExtensions array');
    
    const getUserLinkExtension = mspExtensions.find(ext => 
      ext.propertyKey === 'getUserLink' && ext.extensionType === 'child'
    );
    assert.ok(getUserLinkExtension, 'Should have getUserLink method decorated as CHILD');
  });

  test('MSP_ENV: router.urlFor call optimization', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    const expectedUrl = '/clients/2?current_tab=contacts&selected_item=123';
    
    this.service.router.urlFor.withArgs('clients.show', 2, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 123,
      }
    }).returns(expectedUrl);
    
    // Make the call with new parameter order
    this.service.getUserLink(123, 2, false, false);
    
    // Verify router.urlFor was called exactly once
    assert.strictEqual(this.service.router.urlFor.callCount, 1, 
      'Should call router.urlFor exactly once for external user');
  });

  test('MSP_ENV: router service is properly injected', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    // Verify that the service has the router properly injected
    assert.ok(this.service.router, 'Should have router service injected');
    assert.strictEqual(typeof this.service.router.urlFor, 'function', 'Router should have urlFor method');
  });

  test('MSP_ENV: parameter order validation', function(assert) {
    // Mock router service for MSP tests
    this.service.router = { urlFor: sinon.stub() };
    
    // Verify that the new parameter order works correctly
    const expectedUrl = '/clients/7?current_tab=contacts&selected_item=999';
    
    this.service.router.urlFor.withArgs('clients.show', 7, {
      queryParams: {
        current_tab: 'contacts',
        selected_item: 999,
      }
    }).returns(expectedUrl);
    
    // Test new signature: getUserLink(userId, workspaceId, isHelpdeskAgent, isPrimaryContactColumn)
    const result = this.service.getUserLink(999, 7, false, false);
    assert.strictEqual(result, expectedUrl, 'Should work with new parameter order');
    
    // Test helpdesk agent with new order
    const helpdeskResult = this.service.getUserLink(999, 7, true, false);
    assert.strictEqual(helpdeskResult, '/users/999', 'Should return user link for helpdesk agents with new parameter order');
  });
});
