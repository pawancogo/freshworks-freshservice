import Service from '@ember/service';
import md5  from 'ember-md5';

export default class Md5Service extends Service {

  encrypt(value, key, raw) {
    return md5(value, key, raw);
  }
}