function escapeHTML(value) {
  return String(value)
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;')
    .replaceAll("'", '&#039;');
}

// Delivery-ceremony mail. Every email here is a convenience, never access
// control: the app works whether or not any of this arrives.
export class ResendMailer {
  constructor({ apiKey, origin, from = 'Lucky Dangle <hello@mail.luckydangle.com>', fetchImpl = fetch }) {
    if (!apiKey) throw new Error('Resend API key is missing');
    this.apiKey = apiKey;
    this.origin = origin.replace(/\/$/, '');
    this.from = from;
    this.fetch = fetchImpl;
  }

  async sendPurchaseWelcome({ to, displayName, nameToken, stampToken, idempotencyKey }) {
    const name = escapeHTML(displayName || 'there');
    const params = new URLSearchParams({ d: nameToken });
    if (stampToken) params.set('y', stampToken);
    const url = `${this.origin}/you-just-got-lucky?${params}`;
    return this.send({
      to,
      subject: `You're in luck — Lucky Dangle is yours`,
      idempotencyKey,
      text: `Hi ${displayName || 'there'},\n\nLucky Dangle is yours. This link is your download page — today and any day you need it again:\n${url}\n\nMac and Windows both live there. Install, look up, and your charm drops in.\n\nKeep this email. It is the way back to your downloads, and to the little button that writes your name into the app.`,
      html: `<p>Hi ${name},</p><p>Lucky Dangle is yours.</p><p><a href="${url}">Open your download page</a></p><p>Mac and Windows both live there. Install, look up, and your charm drops in.</p><p>Keep this email — it is the way back to your downloads, and to the little button that writes your name into the app.</p>`,
    });
  }

  async sendEnterpriseInvite({ to, organizationName, slug, stampToken, idempotencyKey }) {
    const org = escapeHTML(organizationName);
    const pageURL = `${this.origin}/enterprise/${encodeURIComponent(slug)}/`;
    const stampURL = `${this.origin}/yours?t=${encodeURIComponent(stampToken)}`;
    return this.send({
      to,
      subject: `${organizationName} sent you a Lucky Dangle`,
      idempotencyKey,
      text: `Good news: ${organizationName} got you a Lucky Dangle — a lucky charm that hangs on your screen.\n\nGet yours here:\n${pageURL}\n\nOnce it's hanging, one optional flourish: open this link on the same computer and the charm will proudly say its luck is brought to you by ${organizationName}.\n${stampURL}\n\nKeep this email for future computers.`,
      html: `<p>Good news: <strong>${org}</strong> got you a Lucky Dangle — a lucky charm that hangs on your screen.</p><p><a href="${pageURL}">Get your Lucky Dangle</a></p><p>Once it's hanging, one optional flourish: open the link below on the same computer, and the charm will proudly say its luck is brought to you by ${org}.</p><p><a href="${stampURL}">Make it ${org}'s</a></p><p>Keep this email for future computers.</p>`,
    });
  }

  async sendAdminLink({ to, organizationName, slug, claim, idempotencyKey }) {
    const name = escapeHTML(organizationName);
    const url = `${this.origin}/enterprise/${encodeURIComponent(slug)}/admin?token=${encodeURIComponent(claim)}`;
    return this.send({
      to,
      subject: `Manage ${organizationName}'s Lucky Dangle seats`,
      idempotencyKey,
      text: `Open your private ${organizationName} administrator page:\n${url}\n\nThis link expires in 15 minutes.`,
      html: `<p>Open your private ${name} Lucky Dangle administrator page.</p><p><a href="${url}">Manage team seats</a></p><p>This link expires in 15 minutes.</p>`,
    });
  }

  async send({ to, subject, text, html, idempotencyKey }) {
    const response = await this.fetch('https://api.resend.com/emails', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${this.apiKey}`,
        'Content-Type': 'application/json',
        'Idempotency-Key': idempotencyKey,
      },
      body: JSON.stringify({
        from: this.from,
        to: [to],
        reply_to: 'hello@luckydangle.com',
        subject,
        text,
        html,
      }),
    });
    if (!response.ok) throw new Error(`Resend request failed: ${response.status}`);
    return response.json();
  }
}
