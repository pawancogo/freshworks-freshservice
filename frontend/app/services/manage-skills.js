import Service, { inject as service } from '@ember/service';

export default class ManageSkillsService extends Service {
  @service fetch;

  /**
   * Fetch agent skills (GET request)
   * @param {Object} params
   * @returns {Promise}
   */
  async fetchAgentSkills(params =  { }) {
    const queryParams = new URLSearchParams(params);
    return this.fetch.request(`skills/agent-skills?${queryParams.toString()}`);
  }

  /**
   * Dissociate skill
   * @param {*} agentId - agent id
   * @param {*} skills - array of skills
   * @returns {Promise}
   */
  async dissociateAgentSkills(agentId, skills) {
    const body = {
      agent_skills: skills.map(skill => ({
        agent_id: agentId,
        skill_id: skill.id
      }))
    };

    return this.fetch.request(`skills/agent-skills/dissociate`, {
      method: 'PUT',
      body
    });
  }

  /**
   * Update single skill
   * @param {*} skill- updated skill hash
   * @returns {Promise}
   */
  async updateAgentSkill(skill) {
    return this.fetch.request('skills/agent-skills/update', {
      method: 'PUT',
      body: skill
    });
  }

  /**
   * Enable agent skills
   * @param {*} skills - updated skills hash 
   * @returns { Promise }
   */
  async enableAgentSkills(skills) {
    return this.fetch.request('skills/agent-skills/enable', {
      method: 'PUT',
      body: {
        agent_skills: skills
      }
    });
  }

  /**
   * Disable agent skills
   * @param {*} skills - updated skills hash
   * @returns {Promise}
   */
  async disableAgentSkills(skills) {
    return this.fetch.request('skills/agent-skills/disable', {
      method: 'PUT',
      body: {
        agent_skills: skills
      }
    });
  }
}
