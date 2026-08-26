/*
* 
* Extension of ember-session-storage
*
* Additional methods:
* 1. removeItem - when you want to remove single json key from the storage(similar to removeItem)
*/

import StorageObject from 'ember-local-storage/session/object';

const Storage = StorageObject.extend({

  removeItem(key){
    /* 
      reason for commenting below code: If key is deleted not able to set again deleted key from ember to ember redirection
      // const storageContent = get(this, 'content');

      // delete storageContent[key];

      // // Do not change to set(this, 'content', content)
      // this.set('content', storageContent);
    */

    this.set(key, undefined);
  }

});

export default Storage;
