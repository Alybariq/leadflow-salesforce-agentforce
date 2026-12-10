import extensions from './ianaExtensions';

const validExtensions = new Set(extensions);

export function isValidEmail(email) {
    if (typeof email !== 'string' || email.length > 80 ||
        !/^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/.test(email)) {
        return false;
    }
    const [local, domain] = email.split('@');
    if (local.length > 64 || local.startsWith('.') ||
        local.endsWith('.') || local.includes('..')) {
        return false;
    }
    try {
        // URL converts international domain names to IANA's ASCII representation.
        const asciiDomain = new URL(`https://${domain}`).hostname.toLowerCase();
        if (/[/:?#%\\]/.test(domain)) { return false; }
        const labels = asciiDomain.split('.');
        return labels.every(label => /^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$/.test(label)) &&
            validExtensions.has(labels[labels.length - 1]);
    } catch (error) {
        return false;
    }
}