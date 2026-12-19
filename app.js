// Secure authentication example.
// Password is supplied through an environment variable.

const password = process.env.DEMO_PASSWORD;

function authenticate(input) {
    if (!password) {
        throw new Error("Authentication configuration is missing.");
    }

    return input === password;
}

module.exports = {
    authenticate
};
