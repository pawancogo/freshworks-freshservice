import { getContext } from '@ember/test-helpers';
import { getSinonContext } from 'freshservice/tests/lib/sinon-context';

const stubRouter = () => {
    let context = getContext();
    let sinon = getSinonContext();
  
    let router = context.owner.lookup('service:router');
    sinon.stub(router, 'transitionTo');
  
    context.set('router', router);
  
    return router;
  }
  
  const setupRouteWillChange = (router, fromRouteName) => {
    router.transitionTo.callsFake((routeName) => {
      const fakeTransition = {
        from: { name: fromRouteName },
        to: { name: routeName },
        abort: () => {}
      };
      router.trigger('routeWillChange', fakeTransition);
    });
  }

  export { stubRouter, setupRouteWillChange };