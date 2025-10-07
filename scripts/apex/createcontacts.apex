// === Helper ===
private static String zpad(Integer n, Integer width) {
    String s = String.valueOf(n);
    while ( s.length() < width ) s = '0' + s;
    return s;
}

// === Crea (o reutiliza) la cuenta demo y añade 150 contactos ===
Account demo;
List<Account> existing = [SELECT Id FROM Account WHERE Name = 'Demo LWC Contacts' LIMIT 1];
if (existing.isEmpty()) {
    demo = new Account(Name = 'Demo LWC Contacts');
    insert demo;
} else {
    demo = existing[0];
}

Id ACCOUNT_ID = demo.Id;
Integer N = 1999;

List<Contact> toIns = new List<Contact>();

List<String> titles = new List<String>{'Analyst','Manager','Director','Consultant','Sales Rep'};
for (Integer i = 1; i <= N; i++) {
    String ix = zpad(i, 4); // << sustituye padLeft por helper
    // Alterna títulos de forma determinista sin usar  directamente
    String tt = titles[Math.mod(i, titles.size())];

    toIns.add(new Contact(
        AccountId = ACCOUNT_ID,
        FirstName = 'Nombre' + ix,
        LastName  = 'Apellido' + ix,
        Email     = 'demo_' + ix + '@example.demo',
        Title     = tt,
        Phone     = '611' + ix
    ));
}

insert toIns;
System.debug('Cuenta demo: ' + ACCOUNT_ID + ' con ' + N + ' contactos.');
