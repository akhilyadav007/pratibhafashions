/* ==================================================================
   RAZORPAY STANDARD CHECKOUT
   The order is created on the server and the signature is verified
   on the server. Nothing here can be trusted on its own — the browser
   only opens the modal and reports back.
   Never put the Razorpay key_secret in this file.
   ================================================================== */
var API        = '/api/registrations';   // your Rails endpoint
var COURSE_FEE = 10000;                  // rupees
var BOOKING_PCT= 0.20;                   // 20% taken at registration

var booking = {};

function showStep(n){
  ['step1','step2','step3'].forEach(function(id,i){
    document.getElementById(id).classList.toggle('show', i === n-1);
  });
  [1,2,3].forEach(function(i){
    document.getElementById('st'+i).className = i===n ? 'on' : (i<n ? 'done' : '');
  });
  document.getElementById('register').scrollIntoView({behavior:'smooth', block:'start'});
}

/* ---------- step 1 → 2 ---------- */
document.getElementById('toPay').addEventListener('click', function(){
  var name  = document.getElementById('n').value.trim();
  var phone = document.getElementById('p').value.replace(/\D/g,'');
  var bad   = document.getElementById('err1');
  if (name.length < 3 || phone.length !== 10){ bad.classList.add('show'); return; }
  bad.classList.remove('show');

  booking = {
    name:  name,
    phone: phone,
    city:  document.getElementById('c').value.trim(),
    level: document.getElementById('e').value,
    slot:  document.getElementById('t').value,
    amount: Math.round(COURSE_FEE * BOOKING_PCT)
  };
  document.getElementById('payfor').textContent =
    booking.name + ' · ' + booking.slot + ' batch';
  showStep(2);
});

/* ---------- step 2: pay ---------- */
/* rzp.open() must run inside the click handler — browsers block popups
   opened from an async callback. So we create the order first, then open. */
document.getElementById('pay').addEventListener('click', function(){
  var btn = this;
  var bad = document.getElementById('err2');
  bad.classList.remove('show');
  btn.disabled = true;
  btn.textContent = 'Opening secure checkout…';

  createOrder(booking).then(function(order){
    btn.disabled = false;
    btn.textContent = 'Pay ₹2,000 securely';
    openCheckout(order);
  }).catch(function(){
    btn.disabled = false;
    btn.textContent = 'Pay ₹2,000 securely';
    bad.classList.add('show');
  });
});

/* POST the student's details, get back { id, order_id, key_id, amount }.
   The server calls Razorpay Orders API with amount in paise. */
function createOrder(data){
  return fetch(API, {
    method: 'POST',
    headers: {'Content-Type':'application/json'},
    body: JSON.stringify(data)
  }).then(function(r){
    if (!r.ok) throw new Error('order failed');
    return r.json();
  });
}

function openCheckout(order){
  var rzp = new Razorpay({
    key:      order.key_id,                  // key_id only, never the secret
    order_id: order.order_id,                // ties payment to the order
    amount:   order.amount,                  // paise, from the server
    currency: 'INR',
    name:        'Pratibha Fashion Designing',
    description: '3 month course — registration amount',
    prefill: {
      name:    booking.name,
      contact: '+91' + booking.phone          // country code cuts OTP drop-off
    },
    notes: { city: booking.city, batch: booking.slot },
    theme: { color: '#4B0F1F' },
    handler: function(res){ verify(order.id, res); },
    modal: {
      ondismiss: function(){
        document.getElementById('err2').classList.add('show');
      }
    }
  });
  rzp.on('payment.failed', function(){
    document.getElementById('err2').classList.add('show');
  });
  rzp.open();
}

/* The server recomputes the HMAC and only then marks the seat booked.
   A successful modal means nothing until this call comes back ok. */
function verify(registrationId, res){
  fetch(API + '/' + registrationId + '/verify', {
    method: 'POST',
    headers: {'Content-Type':'application/json'},
    body: JSON.stringify({
      razorpay_order_id:   res.razorpay_order_id,
      razorpay_payment_id: res.razorpay_payment_id,
      razorpay_signature:  res.razorpay_signature
    })
  }).then(function(r){ return r.ok ? r.json() : Promise.reject(); })
    .then(function(out){
      document.getElementById('regid').textContent = out.receipt || res.razorpay_payment_id;
      showStep(3);
    })
    .catch(function(){
      document.getElementById('err2').classList.add('show');
    });
}

document.getElementById('back').addEventListener('click', function(){ showStep(1); });
