import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { setupWindowMock } from 'ember-window-mock';

module('Unit | Service | logger', function(hooks) {
  setupTest(hooks);
  setupWindowMock(hooks);

  let originalEnv;

  hooks.beforeEach(function() {
    this.service = this.owner.lookup('service:logger');
    originalEnv = window.APP_ENV;
  });

  hooks.afterEach(function() {
    window.APP_ENV = originalEnv;
  });

  test('shouldLog returns true in development environment', function(assert) {
    window.APP_ENV = 'development';
    assert.true(this.service.shouldLog());
  });

  test('shouldLog returns true in staging environment', function(assert) {
    window.APP_ENV = 'staging';
    assert.true(this.service.shouldLog());
  });

  test('shouldLog returns false in production environment', function(assert) {
    window.APP_ENV = 'production';
    assert.false(this.service.shouldLog());
  });

  test('log method works in development environment', function(assert) {
    window.APP_ENV = 'development';
    const consoleLogSpy = sinon.spy(console, 'log');
    
    this.service.log('test message', 'arg1', 'arg2');
    
    assert.true(consoleLogSpy.calledWith('[LOG]: test message', 'arg1', 'arg2'));
    consoleLogSpy.restore();
  });

  test('info method works in development environment', function(assert) {
    window.APP_ENV = 'development';
    const consoleInfoSpy = sinon.spy(console, 'info');
    
    this.service.info('test message', 'arg1', 'arg2');
    
    assert.true(consoleInfoSpy.calledWith('[INFO]: test message', 'arg1', 'arg2'));
    consoleInfoSpy.restore();
  });

  test('warn method works in development environment', function(assert) {
    window.APP_ENV = 'development';
    const consoleWarnSpy = sinon.spy(console, 'warn');
    
    this.service.warn('test message', 'arg1', 'arg2');
    
    assert.true(consoleWarnSpy.calledWith('[WARN]: test message', 'arg1', 'arg2'));
    consoleWarnSpy.restore();
  });

  test('error method works in development environment', function(assert) {
    window.APP_ENV = 'development';
    const consoleErrorSpy = sinon.spy(console, 'error');
    
    this.service.error('test message', 'arg1', 'arg2');
    
    assert.true(consoleErrorSpy.calledWith('[ERROR]: test message', 'arg1', 'arg2'));
    consoleErrorSpy.restore();
  });

  test('debug method works in development environment', function(assert) {
    window.APP_ENV = 'development';
    const consoleDebugSpy = sinon.spy(console, 'debug');
    
    this.service.debug('test message', 'arg1', 'arg2');
    
    assert.true(consoleDebugSpy.calledWith('[DEBUG]: test message', 'arg1', 'arg2'));
    consoleDebugSpy.restore();
  });

  test('logging methods do not log in production environment', function(assert) {
    window.APP_ENV = 'production';
    const consoleLogSpy = sinon.spy(console, 'log');
    const consoleInfoSpy = sinon.spy(console, 'info');
    const consoleWarnSpy = sinon.spy(console, 'warn');
    const consoleErrorSpy = sinon.spy(console, 'error');
    const consoleDebugSpy = sinon.spy(console, 'debug');
    
    this.service.log('test message');
    this.service.info('test message');
    this.service.warn('test message');
    this.service.error('test message');
    this.service.debug('test message');
    
    assert.false(consoleLogSpy.called);
    assert.false(consoleInfoSpy.called);
    assert.false(consoleWarnSpy.called);
    assert.false(consoleErrorSpy.called);
    assert.false(consoleDebugSpy.called);
    
    consoleLogSpy.restore();
    consoleInfoSpy.restore();
    consoleWarnSpy.restore();
    consoleErrorSpy.restore();
    consoleDebugSpy.restore();
  });
}); 