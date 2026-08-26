/*
* Setting moment locale to the user's locale on initial load
* ember-cli-moment-shim sets the first lang(ar) mentioned in environment.js config
* as moment's lang while defining. This stays as the lang until fs.js file is loaded and
* the user's lang is set in route/application.js. Due to this there is an intermediary 
* state(until fs.js is executed) where all new dates are rendered in arabic.
* 
* This code gets appended to end of our vendor.js file and will set the user's lang as moment's lang.
*/
;(function (global, factory) {
  typeof exports === 'object' && typeof module !== 'undefined'
      && typeof require === 'function' ? factory(require('../moment')) :
  typeof define === 'function' && define.amd ? define(['../moment'], factory) :
  factory(global.moment)
}(this, (function (moment) { 'use strict';
  
  return moment.locale(window.userLocale || 'en');

})));
