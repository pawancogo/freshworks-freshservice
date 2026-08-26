import Helper from '@ember/component/helper';

/*
  {{join-array [] concatStr=' > '}}
*/

export default class JoinArray extends Helper {
    compute([arr], { concatStr = '' }) {
        return arr.join(`${concatStr}`);
    }
}
