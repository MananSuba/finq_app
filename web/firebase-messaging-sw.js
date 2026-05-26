importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-app-compat.js");
importScripts("https://www.gstatic.com/firebasejs/10.7.0/firebase-messaging-compat.js");

// Your Firebase web config — must match firebase_options.dart web config
firebase.initializeApp({
  apiKey: "AIzaSyAyfLIHgM9-hL7P3s6hQm7LrQLEKLTizQk",
  authDomain: "finq-app-2026.firebaseapp.com",
  projectId: "finq-app-2026",
  storageBucket: "finq-app-2026.firebasestorage.app",
  messagingSenderId: "597174544086",
  appId: "1:597174544086:web:a2335c4536f5bb5bcbcb77",
});

const messaging = firebase.messaging();

// Handle background push notifications
messaging.onBackgroundMessage(function (payload) {
  console.log("FinQ background message:", payload);
  const { title, body } = payload.notification ?? {};
  self.registration.showNotification(title ?? "FinQ Alert", {
    body: body ?? "",
    icon: "/icons/Icon-192.png",
    badge: "/icons/Icon-192.png",
  });
});
