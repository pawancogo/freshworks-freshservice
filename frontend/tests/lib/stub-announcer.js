import sinon from 'sinon';
import { getContext } from '@ember/test-helpers';

const stubAnnouncer = (type = 'announce') => {
  let announcer =  getContext().owner.lookup('service:announcer');
  return sinon.stub(announcer, type);
}

const restoreAnnouncer = (announcerStub) => {
  return announcerStub?.restore?.();
}

export { stubAnnouncer, restoreAnnouncer }