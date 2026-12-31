/* Bridge between the app and the Twilio Voice SDK, the one the web app uses.
   Commands arrive as CrmPhone.<name>(); everything that happens is posted back
   to the CrmPhoneEvents channel. */
window.CrmPhone = (function () {
  let device = null;
  let call = null;
  let attempt = 0;

  const post = (type, data) => CrmPhoneEvents.postMessage(JSON.stringify({ type, ...data }));

  const fail = (type, err) => post(type, {
    code: err?.code ?? err?.twilioError?.code ?? null,
    message: err?.message ?? null,
  });

  const bind = (next) => {
    call = next;
    const over = () => {
      if (call !== next) return;
      call = null;
      post('ended');
    };
    next.on('ringing', () => post('ringing'));
    next.on('accept', () => post('accept'));
    next.on('disconnect', over);
    next.on('cancel', over);
    next.on('reject', over);
    next.on('error', (err) => {
      fail('callError', err);
      over();
    });
  };

  return {
    async start(token) {
      try {
        device = new Twilio.Device(token, { logLevel: 5 });
        device.on('registered', () => post('registered'));
        device.on('unregistered', () => post('unregistered'));
        device.on('tokenWillExpire', () => post('tokenWillExpire'));
        device.on('error', (err) => fail('deviceError', err));
        device.on('incoming', (incoming) => {
          bind(incoming);
          post('incoming', { from: incoming.parameters?.From ?? null });
        });
        await device.register();
      } catch (err) {
        fail('deviceError', err);
      }
    },
    async register() {
      try {
        if (device && device.state === 'unregistered') await device.register();
      } catch (err) {
        fail('deviceError', err);
      }
    },
    updateToken(token) {
      try {
        device.updateToken(token);
      } catch (err) {
        fail('deviceError', err);
      }
    },
    async connect(params) {
      const mine = ++attempt;
      try {
        const next = await device.connect({ params });
        if (mine !== attempt) {
          next.disconnect();
          return;
        }
        bind(next);
        post('ringing');
      } catch (err) {
        fail('callError', err);
      }
    },
    accept() {
      try {
        call.accept();
      } catch (err) {
        fail('callError', err);
      }
    },
    reject() {
      if (call) call.reject();
      call = null;
    },
    hangup() {
      attempt += 1;
      const current = call;
      call = null;
      if (current) current.disconnect();
      else if (device) device.disconnectAll();
    },
    mute(on) {
      if (call) call.mute(on);
    },
    destroy() {
      this.hangup();
      if (device) device.destroy();
      device = null;
    },
  };
})();
