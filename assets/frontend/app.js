const appConfig = window.APP_CONFIG || {};
const state = {
  token: null,
  products: [],
  cart: []
};

const elements = {
  authPanel: document.getElementById('authPanel'),
  storePanel: document.getElementById('storePanel'),
  loginForm: document.getElementById('loginForm'),
  username: document.getElementById('username'),
  password: document.getElementById('password'),
  productList: document.getElementById('productList'),
  cartItems: document.getElementById('cartItems'),
  cartTotal: document.getElementById('cartTotal'),
  statusBox: document.getElementById('statusBox'),
  logoutBtn: document.getElementById('logoutBtn'),
  checkoutBtn: document.getElementById('checkoutBtn')
};

function setStatus(message, type = 'info') {
  elements.statusBox.textContent = message;
  elements.statusBox.className = 'status';
  if (type === 'error') {
    elements.statusBox.style.background = '#fff0f0';
    elements.statusBox.style.color = '#d94b4b';
    elements.statusBox.style.borderColor = '#f2c7c7';
  } else if (type === 'success') {
    elements.statusBox.style.background = '#ebf8f1';
    elements.statusBox.style.color = '#1a9f6f';
    elements.statusBox.style.borderColor = '#c7ebdc';
  } else {
    elements.statusBox.style.background = '#ebf8f1';
    elements.statusBox.style.color = '#1a9f6f';
    elements.statusBox.style.borderColor = '#c7ebdc';
  }
}

function setMessage(text, kind = 'info') {
  const existing = document.querySelector('.message-box');
  if (existing) existing.remove();

  if (!text) return;

  const el = document.createElement('div');
  el.className = `message-box ${kind}`;
  el.textContent = text;
  elements.storePanel.prepend(el);
}

function getPool() {
  if (!appConfig.userPoolId || !appConfig.userPoolClientId || !appConfig.region) {
    throw new Error('Please configure the Cognito values in assets/frontend/config.js');
  }

  return new AmazonCognitoIdentity.CognitoUserPool({
    UserPoolId: appConfig.userPoolId,
    ClientId: appConfig.userPoolClientId
  });
}

function getCognitoUser(username) {
  const pool = getPool();
  return new AmazonCognitoIdentity.CognitoUser({
    Username: username,
    Pool: pool
  });
}

function login(username, password) {
  return new Promise((resolve, reject) => {
    const authDetails = new AmazonCognitoIdentity.AuthenticationDetails({
      Username: username,
      Password: password
    });

    const cognitoUser = getCognitoUser(username);

    cognitoUser.authenticateUser(authDetails, {
      onSuccess: (result) => {
        state.token = result.getAccessToken().getJwtToken();
        resolve(result);
      },
      onFailure: (err) => reject(err),
      newPasswordRequired: () => reject(new Error('User must change password first.'))
    });
  });
}

async function fetchProducts() {
  if (!state.token) return;

  const res = await fetch(`${appConfig.apiUrl}/products`, {
    headers: {
      Authorization: state.token,
      'Content-Type': 'application/json'
    }
  });

  if (!res.ok) {
    const body = await res.text();
    throw new Error(`Failed to load products (${res.status}): ${body}`);
  }

  const data = await res.json();
  state.products = data.products || [];
  renderProducts();
}

function renderProducts() {
  if (!state.products.length) {
    elements.productList.innerHTML = '<p class="muted">No products available.</p>';
    return;
  }

  elements.productList.innerHTML = state.products.map((product) => `
    <article class="product-card panel">
      <h3>${product.name}</h3>
      <div class="product-meta">
        <span>${product.category}</span>
        <span class="price">$${Number(product.price).toFixed(2)}</span>
      </div>
      <p class="muted">${product.description}</p>
      <div class="product-meta">
        <span>${product.in_stock ? 'In stock' : 'Out of stock'}</span>
        <span>${product.id}</span>
      </div>
      <button class="primary" data-product-id="${product.id}" ${product.in_stock ? '' : 'disabled'}>
        Add to cart
      </button>
    </article>
  `).join('');

  document.querySelectorAll('[data-product-id]').forEach((button) => {
    button.addEventListener('click', () => addToCart(button.dataset.productId));
  });
}

function addToCart(productId) {
  const product = state.products.find((item) => item.id === productId);
  if (!product) return;

  const existing = state.cart.find((item) => item.id === productId);
  if (existing) {
    existing.quantity += 1;
  } else {
    state.cart.push({ ...product, quantity: 1 });
  }

  renderCart();
}

function renderCart() {
  if (!state.cart.length) {
    elements.cartItems.innerHTML = '<p class="muted">Your cart is empty.</p>';
    elements.cartTotal.textContent = '$0.00';
    return;
  }

  elements.cartItems.innerHTML = state.cart.map((item) => `
    <div class="cart-item">
      <div>
        <strong>${item.name}</strong><br />
        <small>Qty: ${item.quantity}</small>
      </div>
      <span>$${(item.price * item.quantity).toFixed(2)}</span>
    </div>
  `).join('');

  const total = state.cart.reduce((sum, item) => sum + item.price * item.quantity, 0);
  elements.cartTotal.textContent = `$${total.toFixed(2)}`;
}

async function placeOrder() {
  if (!state.cart.length) {
    setMessage('Please add at least one product to the cart.', 'error');
    return;
  }

  const body = {
    items: state.cart.map((item) => ({
      id: item.id,
      name: item.name,
      quantity: item.quantity,
      price: item.price
    })),
    shipping_address: {
      street: '123 Main St',
      city: 'Seattle',
      state: 'WA',
      postal_code: '98101',
      country: 'US'
    }
  };

  const response = await fetch(`${appConfig.apiUrl}/orders`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: state.token
    },
    body: JSON.stringify(body)
  });

  if (!response.ok) {
    const errorText = await response.text();
    throw new Error(`Order failed (${response.status}): ${errorText}`);
  }

  const result = await response.json();
  state.cart = [];
  renderCart();
  setMessage(`Order created successfully: ${result.order?.order_id || 'unknown'}`, 'success');
  setStatus('Order placed', 'success');
}

function showAuthenticatedView() {
  elements.authPanel.classList.add('hidden');
  elements.storePanel.classList.remove('hidden');
  elements.logoutBtn.classList.remove('hidden');
}

function showAnonymousView() {
  elements.authPanel.classList.remove('hidden');
  elements.storePanel.classList.add('hidden');
  elements.logoutBtn.classList.add('hidden');
  state.token = null;
  state.cart = [];
  renderCart();
}

async function handleLogin(event) {
  event.preventDefault();

  const username = elements.username.value.trim();
  const password = elements.password.value;

  try {
    setStatus('Signing in...');
    await login(username, password);
    showAuthenticatedView();
    await fetchProducts();
    setStatus('Authenticated', 'success');
    setMessage('Logged in successfully.', 'success');
  } catch (error) {
    console.error(error);
    setMessage(error.message || 'Login failed', 'error');
    setStatus('Login failed', 'error');
  }
}

function handleLogout() {
  const pool = getPool();
  const cognitoUser = pool.getCurrentUser();
  if (cognitoUser) {
    cognitoUser.signOut();
  }

  showAnonymousView();
  setMessage('You have been logged out.', 'info');
  setStatus('Logged out');
}

async function onCheckout() {
  try {
    setStatus('Creating order...');
    await placeOrder();
  } catch (error) {
    console.error(error);
    setMessage(error.message || 'Order failed', 'error');
    setStatus('Order failed', 'error');
  }
}

elements.loginForm.addEventListener('submit', handleLogin);
elements.logoutBtn.addEventListener('click', handleLogout);
elements.checkoutBtn.addEventListener('click', onCheckout);

renderCart();
showAnonymousView();
setStatus('Ready');
