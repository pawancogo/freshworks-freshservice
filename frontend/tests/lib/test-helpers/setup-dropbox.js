import { set } from '@ember/object';
/**
 * Setup dropbox for your integration & acceptance tests. Always call this function after 
 * rendering component to override vendor dropbox.js
 */

const setupDropbox = function(files) {
  class DropboxApp {
    constructor(files) {
      this.files = files;
    }

    choose(options) {
      options.success(this.files);
    }
  }

  set(window, 'Dropbox', new DropboxApp(files));
};

export { setupDropbox };