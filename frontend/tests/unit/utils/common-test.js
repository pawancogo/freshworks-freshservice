import { module, test, skip } from 'qunit';
import window from 'ember-window-mock';
import sinon from 'sinon';
import {
  conditionalLogger,
  getFileExtension,
  convertImageToFileBinary,
  hookDynamicBannerBasedCalc ,
  getStickyTopOffset,
	isObjectEmpty,
  nullifyEmptyObject,
  navigateToModuleDetails,
  nativeFormSubmit,
  getLanguageNameByCode,
  trackInAnalytics,
  trackInUserPilot,
  isFroalaHtmlVisuallyEmpty
} from 'freshservice/utils/common';

module('Unit | Utility | common', function () {

  test('isFroalaHtmlVisuallyEmpty treats empty paragraphs and br-only HTML as empty', function (assert) {
    assert.ok(isFroalaHtmlVisuallyEmpty(''), 'empty string');
    assert.ok(isFroalaHtmlVisuallyEmpty('<p><br></p>'), 'single empty p with br');
    assert.ok(
      isFroalaHtmlVisuallyEmpty(
        '<div style="font-size: 14px;"><div><div><p><br></p></div></div></div>'
      ),
      'nested empty divs with p/br (template-style placeholder)'
    );
    assert.notOk(
      isFroalaHtmlVisuallyEmpty('<p>Hello</p>'),
      'non-empty text is not visually empty'
    );
    assert.notOk(
      isFroalaHtmlVisuallyEmpty('<p><img src="x" alt=""></p>'),
      'image-only content is not visually empty'
    );
  });

  test('conditionalLogger is not enabled on page load', function(assert) {
    assert.notEqual(conditionalLogger.log, window.console.log, "conditionalLogger is not enabled on page load");
  });

  skip('conditionalLogger is enabled on page load (depends on window.location.search)', function(assert) {
    window.location.search = "debug=true";
    assert.equal(conditionalLogger.log, window.console.log, "conditionalLogger is enabled on page load");
  });

  test('File name extension extractor', function(assert) {
    assert.equal(getFileExtension('Dockerfile'), '', "File name without extension is working");
    assert.equal(getFileExtension('.env'), '', "Hidden file name extension is working");
    assert.equal(getFileExtension('sample.'), '', "File name ends with dot is working");
    assert.equal(getFileExtension('index.html'), '.html', "File name with single extension is working");
    assert.equal(getFileExtension('index.html.erb'), '.erb', "File name with multiple dot is working");
    assert.equal(getFileExtension('.travis.yml'), '.yml', "File name with starts with dot and have extension is working");
  });

  test('Convert encoded image string to formdata wiht file binary', function(assert) {
    assert.throws(() => {
      convertImageToFileBinary('')
    },
    'Error: Unencoded string cannot be decoded and converted to binary');

    assert.ok(
      convertImageToFileBinary('data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAgAAAAIAQMAAAD+wSzIAAAABlBMVEX///+/v7+jQ3Y5AAAADklEQVQI12P4AIX8EAgALgAD/aNpbtEAAAAASUVORK5CYII'),
      'Converted image blob data successfully into File blob data'
    )
  });

  test('Calculates correct top offset based on header and dynamic banner heights', function(assert) {
    const headerTopBarEl = document.createElement('div');
    const testEl = document.createElement('div');
    headerTopBarEl.id = 'header-top-bar';
    headerTopBarEl.style.height = '50px';
    testEl.id = 'test-el';
    testEl.style.height = '50px';
    document.body.appendChild(headerTopBarEl);
    document.body.appendChild(testEl);
    hookDynamicBannerBasedCalc([{
      el: testEl,
      skipHeaderHeight: true
    }]);
    assert.equal(testEl.style.top, '0px', "top value is getting set");
  });

  test('Calculates correct top offset based on header and dynamic banner heights when onboarding banner is present', function(assert) {
    const onboardingHeaderEl = document.createElement('div');
    const headerTopBarEl = document.createElement('div');
    const testEl = document.createElement('div');
    onboardingHeaderEl.id = 'personalisation-header';
    onboardingHeaderEl.style.height = '60px';
    headerTopBarEl.id = 'header-top-bar';
    headerTopBarEl.style.height = '50px';
    testEl.id = 'test-el';
    testEl.style.height = '50px';
    document.body.appendChild(onboardingHeaderEl);
    document.body.appendChild(headerTopBarEl);
    document.body.appendChild(testEl);
    const event = new Event('onboardingBannerPositionChanged');
    window.dispatchEvent(event);
    hookDynamicBannerBasedCalc([{
      el: testEl,
      skipHeaderHeight: true
    }]);
    assert.equal(testEl.style.top, onboardingHeaderEl.style.height, "top value for testEl is getting set");
    let stickyTopOffset = getStickyTopOffset(parseInt(headerTopBarEl.style.height));
    assert.equal(stickyTopOffset, parseInt(onboardingHeaderEl.style.height) + parseInt(headerTopBarEl.style.height), "stickyTopOffset value is getting set correctly");
    document.body.removeChild(onboardingHeaderEl);
    document.body.removeChild(headerTopBarEl);
    document.body.removeChild(testEl);
  });

  test('Calculates correct top offset when DEW migration banner is present', function(assert) {
    assert.expect(2);
    const headerTopBarEl = document.createElement('div');
    const dewMigrationBannerEl = document.createElement('div');
    const testEl = document.createElement('div');
    headerTopBarEl.id = 'header-top-bar';
    headerTopBarEl.style.height = '50px';
    dewMigrationBannerEl.id = 'dew_migration_banner';
    dewMigrationBannerEl.style.height = '40px';
    testEl.id = 'test-el';
    testEl.style.height = '50px';
    document.body.appendChild(headerTopBarEl);
    document.body.appendChild(dewMigrationBannerEl);
    document.body.appendChild(testEl);
    hookDynamicBannerBasedCalc([{
      el: testEl,
      skipHeaderHeight: true
    }]);
    assert.equal(testEl.style.top, '40px', "top value includes DEW migration banner height");
    document.body.removeChild(headerTopBarEl);
    document.body.removeChild(dewMigrationBannerEl);
    document.body.removeChild(testEl);

    // Test with sticky element
    const headerTopBarEl2 = document.createElement('div');
    const dewMigrationBannerEl2 = document.createElement('div');
    const stickyEl = document.createElement('div');
    const testEl2 = document.createElement('div');
    headerTopBarEl2.id = 'header-top-bar';
    headerTopBarEl2.style.height = '50px';
    dewMigrationBannerEl2.id = 'dew_migration_banner';
    dewMigrationBannerEl2.style.height = '40px';
    stickyEl.id = 'sticky-element';
    stickyEl.style.height = '30px';
    testEl2.id = 'test-element-2';
    document.body.appendChild(headerTopBarEl2);
    document.body.appendChild(dewMigrationBannerEl2);
    document.body.appendChild(stickyEl);
    document.body.appendChild(testEl2);
    hookDynamicBannerBasedCalc([{
      el: testEl2,
      stickyElemQuery: '#sticky-element'
    }]);
    assert.equal(testEl2.style.top, '-40px', "top value subtracts DEW migration banner height for sticky elements");
    document.body.removeChild(headerTopBarEl2);
    document.body.removeChild(dewMigrationBannerEl2);
    document.body.removeChild(stickyEl);
    document.body.removeChild(testEl2);
  });

  test('getStickyTopOffset includes DEW migration banner height when present', function(assert) {
    assert.expect(1);
    const dewMigrationBannerEl = document.createElement('div');
    dewMigrationBannerEl.id = 'dew_migration_banner';
    dewMigrationBannerEl.style.height = '35px';
    document.body.appendChild(dewMigrationBannerEl);

    const baseOffset = 65;
    const stickyTopOffset = getStickyTopOffset(baseOffset);

    assert.equal(stickyTopOffset, baseOffset + 35, "stickyTopOffset includes DEW migration banner height");
    document.body.removeChild(dewMigrationBannerEl);
  });

  test('Calculates correct top offset based on header, dynamic banner and additional spacing heights', function(assert) {
    const additionalTopSpacing = 100;
    const headerTopBarEl = document.createElement('div');
    const depEL = document.createElement('div');
    const testEl = document.createElement('div');
    headerTopBarEl.id = 'header-top-bar';
    headerTopBarEl.style.height = '50px';
    depEL.id = 'dynamic-banner';
    testEl.id = 'test-el';
    testEl.style.height = '50px';
    document.body.appendChild(headerTopBarEl);
    document.body.appendChild(depEL);
    document.body.appendChild(testEl);
    hookDynamicBannerBasedCalc([{
      el: testEl,
      skipHeaderHeight: true,
      dependencies: [depEL],
      additionalTopSpacing,
    }]);
    assert.equal(testEl.style.top, '100px', `top value is getting set ${additionalTopSpacing}px`);
  });

  test('Calculates correct top offset with sticky element present', function(assert) {
    assert.expect(2);
    const headerTopBarEl = document.createElement('div');
    headerTopBarEl.id = 'header-top-bar';
    headerTopBarEl.style.height = '65px';
    const dynamicBannerEl = document.createElement('div');
    dynamicBannerEl.id = 'fs-dynamic-banner';
    dynamicBannerEl.style.height = '40px';
    const stickyEl = document.createElement('div');
    stickyEl.id = 'sticky-element';
    stickyEl.style.height = '30px';
    const testEl = document.createElement('div');
    testEl.id = 'test-element';
    document.body.appendChild(headerTopBarEl);
    document.body.appendChild(dynamicBannerEl);
    document.body.appendChild(stickyEl);
    document.body.appendChild(testEl);
    hookDynamicBannerBasedCalc([{
      el: testEl,
      stickyElemQuery: '#sticky-element'
    }]);
    assert.ok(testEl.style.top, 'Top style is set with sticky element');
    assert.equal(testEl.style.top, '-40px', 'Banner height subtracted from top with sticky element');
    document.body.removeChild(headerTopBarEl);
    document.body.removeChild(dynamicBannerEl);
    document.body.removeChild(stickyEl);
    document.body.removeChild(testEl);
  });

  test('nullifyEmptyObject test', function (assert) {
    assert.expect(2);
    let result = nullifyEmptyObject({ initiator: {} }, 'initiator');
    assert.strictEqual(result.initiator, null, 'converts empty to null');
    result = nullifyEmptyObject({ initiator: { id: 1, label: 'Nathan Drake' } }, 'initiator');
    assert.notEqual(result.initiator, null, 'When the object is not empty, it is left untouched');
  })

	test('isObjectEmpty test', function (assert) {
		assert.expect(4);
		let result = isObjectEmpty({ key: 'm' });
		assert.false(result, 'When the object is not empty, it returns false');
		result = isObjectEmpty({});
		assert.true(result, 'When the object is empty, it returns true');
		result = isObjectEmpty(null);
		assert.true(result, 'When the object is null, it returns true');
		result = isObjectEmpty(undefined);
		assert.true(result, 'When the object is undefined, it returns true');
	})

  test('Navigate to onboarding journey show url in new tab when clicked from list view with ctrl / cmd key pressed', function(assert) {
    assert.expect(2);
    const originalWindowOpenFn = window.open;
    const params = {
      entity: {
        id: 1,
        showPageUrl: '/support/employee_onboarding/1'
      },
      event: {
        metaKey: true
      },
      module: 'onboarding-request'
    };

    window.open = (url, target) => {
      let pathName = new URL(url).pathname;
      assert.equal(pathName, '/support/employee_onboarding/1');
      assert.equal(target, '_blank');
    }

    navigateToModuleDetails(params);
    window.open = originalWindowOpenFn;
  });

  test('Navigate to offboarding journey show url in new tab when clicked from list view with ctrl / cmd key pressed', function(assert) {
    assert.expect(2);
    const originalWindowOpenFn = window.open;
    const params = {
      entity: {
        id: 1,
        showPageUrl: '/support/employee_offboarding/1'
      },
      event: {
        metaKey: true
      },
      module: 'offboarding-request'
    };

    window.open = (url, target) => {
      let pathName = new URL(url).pathname;
      assert.equal(pathName, '/support/employee_offboarding/1');
      assert.equal(target, '_blank');
    }

    navigateToModuleDetails(params);
    window.open = originalWindowOpenFn;
  });

  test('Navigate to employee journey show url when clicked from list view and the parent ticket is not available', function(assert) {
    let prevHref = window.location.href;
    assert.expect(1);
    const params = {
      entity: {
        id: 1,
        showPageUrl: '/support/employee_onboarding/1'
      },
      event: {},
      module: 'onboarding-request'
    };

    navigateToModuleDetails(params);
    assert.equal(window.location.pathname, '/support/employee_onboarding/1');
    window.location.href = prevHref;
  });

  test('Navigate to parent ticket show url in new tab when clicked from list view with ctrl / cmd and the parent ticket is available', function(assert) {
    assert.expect(2);
    const originalWindowOpenFn = window.open;
    const params = {
      entity: {
        id: 1,
        parentTicket: {
          human_display_id: 2,
          display_id: 2
        },
        showPageUrl: 'a/tickets/2'
      },
      event: {
        metaKey: true
      },
      module: 'onboarding-request'
    };

    window.open = (url, target) => {
      let pathName = new URL(url).pathname;
      assert.equal(pathName, '/a/tickets/2');
      assert.equal(target, '_blank');
    }

    navigateToModuleDetails(params);
    window.open = originalWindowOpenFn;
  });

  test('Navigate to parent ticket show url when clicked from list view and the parent ticket is available', function(assert) {
    assert.expect(2);
    const params = {
      entity: {
        id: 1,
        parentTicket: {
          human_display_id: 2,
          display_id: 2
        }
      },
      event: {},
      module: 'onboarding-request',
      router: {
        transitionTo: (routeName, id) => {
          assert.equal(routeName, 'tickets.show.index');
          assert.equal(id, 2);
        }
      }
    };

    navigateToModuleDetails(params);
  });

  test('Navigate to tickets show url in new tab when clicked from list view with ctrl / cmd key pressed', function(assert) {
    assert.expect(2);
    const originalWindowOpenFn = window.open;
    const params = {
      entity: {
        displayId: 1,
        showPageUrl: '/a/tickets/1'
      },
      event: {
        metaKey: true
      },
      module: 'tickets'
    };

    window.open = (url, target) => {
      let pathName = new URL(url).pathname;
      assert.equal(pathName, '/a/tickets/1');
      assert.equal(target, '_blank');
    }

    navigateToModuleDetails(params);
    window.open = originalWindowOpenFn;
  });

  test('nativeFormSubmit creates and submits a form', function (assert) {
    assert.expect(3);

    let formSubmitted = false;


    // Cache the original submit method
    const originalSubmit = HTMLFormElement.prototype.submit;

    // Mock the form submission
    HTMLFormElement.prototype.submit = function () {
      formSubmitted = true;
    };

    const url = '/test-url';
    const formData = { key: 'value' };

    nativeFormSubmit(url, 'POST', formData);

    const formElement = document.querySelector('form.hide');
    assert.ok(formElement, 'Form element is created');
    assert.equal(formElement.getAttribute('action'), url, 'Form action is set correctly');
    assert.ok(formSubmitted, 'Form is submitted');


    // Restore the original submit method
    HTMLFormElement.prototype.submit = originalSubmit;
  });

  test('nativeFormSubmit does nothing if URL is empty', function (assert) {
    assert.expect(1);

    const initialFormCount = document.querySelectorAll('form').length;

    nativeFormSubmit(''); // Call with an empty URL

    const finalFormCount = document.querySelectorAll('form').length;
    assert.equal(finalFormCount, initialFormCount, 'No form is created when URL is empty');
  });

  test('getLanguageNameByCode returns correct language name for valid codes', function (assert) {
    assert.expect(8);

    // Test common language codes
    assert.equal(getLanguageNameByCode('en'), 'English', 'Returns English for en code');
    assert.equal(getLanguageNameByCode('fr'), 'French', 'Returns French for fr code');
    assert.equal(getLanguageNameByCode('de'), 'German', 'Returns German for de code');
    assert.equal(getLanguageNameByCode('es'), 'Spanish', 'Returns Spanish for es code');
    assert.equal(getLanguageNameByCode('pt-BR'), 'Portuguese (BR)', 'Returns Portuguese (BR) for pt-BR code');
    assert.equal(getLanguageNameByCode('zh-CN'), 'Chinese', 'Returns Chinese for zh-CN code');
    assert.equal(getLanguageNameByCode('ja-JP'), 'Japanese', 'Returns Japanese for ja-JP code');
    assert.equal(getLanguageNameByCode('ar'), 'Arabic', 'Returns Arabic for ar code');
  });

  test('getLanguageNameByCode returns empty string for invalid codes', function (assert) {
    assert.expect(6);

    // Test invalid language codes
    assert.equal(getLanguageNameByCode('invalid'), '', 'Returns empty string for invalid code');
    assert.equal(getLanguageNameByCode('xyz'), '', 'Returns empty string for non-existent code');
    assert.equal(getLanguageNameByCode('EN'), '', 'Returns empty string for case-sensitive mismatch');
    assert.equal(getLanguageNameByCode('en-US'), '', 'Returns empty string for unsupported locale variant');
    assert.equal(getLanguageNameByCode(''), '', 'Returns empty string for empty string');
    assert.equal(getLanguageNameByCode(null), '', 'Returns empty string for null input');
  });

  test('getLanguageNameByCode handles edge cases', function (assert) {
    assert.expect(4);

    // Test edge cases
    assert.equal(getLanguageNameByCode(undefined), '', 'Returns empty string for undefined input');
    assert.equal(getLanguageNameByCode(123), '', 'Returns empty string for numeric input');
    assert.equal(getLanguageNameByCode({}), '', 'Returns empty string for object input');
    assert.equal(getLanguageNameByCode([]), '', 'Returns empty string for array input');
  });

  test('getLanguageNameByCode returns correct names for supported language codes', function (assert) {
    assert.expect(4);

    // Test few language codes from the LANGUAGES constant
    const testCases = [
      { code: 'ar', expected: 'Arabic' },
      { code: 'de', expected: 'German' },
      { code: 'en', expected: 'English' },
      { code: 'hr', expected: 'Croatian' }
    ];

    testCases.forEach(({ code, expected }) => {
      assert.equal(getLanguageNameByCode(code), expected, `Returns ${expected} for ${code} code`);
    });
  });

  test('trackInUserPilot calls userpilot.track when userpilot is available', function (assert) {
    // Arrange: Mock window.userpilot
    const mockUserPilot = {
      track: function() {}
    };
    window.userpilot = mockUserPilot;

    // Spy on the track method
    const trackSpy = sinon.spy(mockUserPilot, 'track');

    // Act
    trackInUserPilot({ eventName: 'test_event', options: { key: 'value' } });

    // Assert
    assert.ok(trackSpy.calledOnce, 'userpilot.track() should be called once');
    assert.ok(trackSpy.calledWith('test_event', { key: 'value' }), 'userpilot.track() should be called with correct parameters');

    // Cleanup
    trackSpy.restore();
    delete window.userpilot;
  });

  test('trackInUserPilot does not call userpilot.track when userpilot is not available', function (assert) {
    // Arrange: Ensure window.userpilot is undefined
    delete window.userpilot;

    // Act
    trackInUserPilot({ eventName: 'test_event', options: { key: 'value' } });

    // Assert: Test passes if no error is thrown when userpilot is undefined
    assert.ok(true, 'should handle missing userpilot gracefully');
  });

  test('trackInUserPilot handles empty options', function (assert) {
    // Arrange: Mock window.userpilot
    const mockUserPilot = {
      track: function() {}
    };
    window.userpilot = mockUserPilot;

    // Spy on the track method
    const trackSpy = sinon.spy(mockUserPilot, 'track');

    // Act
    trackInUserPilot({ eventName: 'test_event' });

    // Assert
    assert.ok(trackSpy.calledWith('test_event', {}), 'userpilot.track() should be called with empty options object');

    // Cleanup
    trackSpy.restore();
    delete window.userpilot;
  });

  test('trackInAnalytics calls userpilot.track when userpilot is available', function (assert) {
    // Arrange: Mock window.userpilot
    const mockUserPilot = {
      track: function() {}
    };
    window.userpilot = mockUserPilot;

    // Spy on the track method
    const userPilotTrackSpy = sinon.spy(mockUserPilot, 'track');

    // Act
    trackInAnalytics({ eventName: 'test_event', options: { key: 'value' } });

    // Assert: Should call userpilot.track (trackInAnalytics now delegates to userpilot)
    assert.ok(userPilotTrackSpy.calledOnce, 'userpilot.track() should be called');
    assert.ok(userPilotTrackSpy.calledWith('test_event', { key: 'value' }), 'userpilot.track() should be called with correct parameters');

    // Cleanup
    userPilotTrackSpy.restore();
    delete window.userpilot;
  });

  test('trackInAnalytics handles userpilot not being available gracefully', function (assert) {
    // Arrange: Ensure window.userpilot is undefined
    delete window.userpilot;

    // Act: Should not throw error when userpilot is undefined
    trackInAnalytics({ eventName: 'test_event', options: { key: 'value' } });

    // Assert: Test passes if no error is thrown when userpilot is undefined
    assert.ok(true, 'should handle missing userpilot gracefully');
  });

});
