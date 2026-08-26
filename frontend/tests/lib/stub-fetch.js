import { getSinonContext } from './sinon-context';
import { getContext } from '@ember/test-helpers';

export const stubFetch = (type = 'request') => {
  let fetch =  getContext().owner.lookup('service:fetch');
  return getSinonContext().stub(fetch, type);
}