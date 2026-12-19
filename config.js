// Secure configuration using an environment variable.
// No hardcoded credentials.

const AWS_ACCESS_KEY = process.env.AWS_KEY;

module.exports = {
    AWS_ACCESS_KEY
};