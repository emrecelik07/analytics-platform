// Tracker adreslerinin ayarlandığı TEK yer. Bir tracker'ı kapatmak için url'yi '' yapın.
window.ANALYTICS = {
  matomo: {
    url: 'http://localhost:8081/',
    siteId: '1'
  },
  umami: {
    url: 'http://localhost:8082/',
    // Sabit test kimliği; kurulum adımı Umami'de website'i bu kimlikle oluşturur
    websiteId: '11111111-1111-4111-8111-111111111111'
  }
};
