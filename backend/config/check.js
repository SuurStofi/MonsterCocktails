// Settings the server cannot run safely without. Returns a list of problems, empty when all is well.
export const configProblems = (env = process.env) => {
  const problems = [];
  if (!env.MONGODB_URI) problems.push('MONGODB_URI is not set');
  if (!env.JWT_SECRET) {
    problems.push('JWT_SECRET is not set');
  } else if (env.NODE_ENV === 'production' && env.JWT_SECRET.length < 32) {
    // A short secret can be guessed offline from any login token, which lets anyone log in as any wallet.
    problems.push('JWT_SECRET must be at least 32 characters in production');
  }
  return problems;
};

export const checkConfig = () => {
  const problems = configProblems();
  if (problems.length === 0) return;
  for (const problem of problems) console.error(`Configuration error: ${problem}`);
  process.exit(1);
};
