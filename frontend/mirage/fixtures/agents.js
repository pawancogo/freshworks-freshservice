import userProperties from "./user";

export default [
  {
    id: 1,
    email: "support@freshservice.com",
    value: "Support",
    scopes: userProperties.agent.scopes,
  },

  {
    id: 2,
    email: "test@freshservice.com",
    value: "Test",
    // agent with no scope to solutions
    scopes: userProperties.agent.scopes.filter((scope) => scope !== "all_solutions"),
  },

  {
    id: 3,
    email: "jerry@freshservice.com",
    value: "Jerry",
    scopes: userProperties.agent.scopes,
  },

  {
    id: 4,
    email: "tom@freshservice.com",
    value: "Tom",
    scopes: userProperties.agent.scopes,
  },
];
