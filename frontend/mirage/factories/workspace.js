import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

const TEMPLATE_TYPES = ['it', 'hr', 'legal', 'finance', 'facilities', 'general', 'blank']

const STATES = {'active': ['active', 'draft'], 'archived': 'archived'}

const WS_NAMES = { 'it': ['IT', 'IT Dev Ops', 'IT Sec Ops'], 'hr': ['HRM'], 'legal': ['Legal'], 'finance': ['Finance'], 'facilities': ['Facilities'], 'general': ['General'], 'blank': ['Blank'] }

export default Factory.extend({
    id(i) {
        return ++i;
    },
    template_type() {
        return faker.random.arrayElement(TEMPLATE_TYPES);
    },
    name() {
        return `${faker.random.arrayElement(WS_NAMES[this.template_type])} ${this.id}`
    },
    description() {
        return faker.lorem.sentence(50);
    },
    created_at() {
        return faker.date.past().toISOString();
    },

    restricted() {
        return false
    },

    business_workspace() {
        return faker.random.boolean();
    },

    workspace_logo() {
        return faker.image.business(325, 325);
    },

    agent_ids() {
        return [];
    },

    withActiveState: trait({
        state() {
            return faker.random.arrayElement(STATES['active']);
        },
    }),

    withArchivedState: trait({
        state() {
            return STATES['archived'];
        }
    }),
    
    asNonDeletable: trait({
        deletable_workspace: false,
        restricted: false,
    }),

    asPrimaryWs: trait({ primary: true, id: 2, template_type: 'it', name: 'IT' }),

    asGlobalWs: trait({
        id: 1,
        name: 'Global',
        template_type: 'global'
    }),

    asDraftWs: trait({
        id: 12,
        name: 'Draft Workspace',
        state: 'draft'
    }),  

    asRestricted: trait({ restricted: true }),

    afterCreate(ws) {
        function getAgentIds(ws) {
            if(ws.template_type === 'global') {
                return ws.agents?.map(agent => parseInt(agent.id)) || [];
            } else {
                return ws.agents?.filter(agent => agent.workspace_ids?.includes(parseInt(ws.id))).map(agent => parseInt(agent.id)) || [];
            }
        }

        let value = getAgentIds(ws);

        !ws.agent_ids.length && ws.update({
            agent_ids: value
        })
    }
});
