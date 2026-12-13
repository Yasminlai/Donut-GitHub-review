package donut;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.*;
import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.*;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

@SpringBootApplication
@RestController
@RequestMapping("/api")
@CrossOrigin
public class Donut {
  private static final SecureRandom RANDOM = new SecureRandom();
  private static final Set<String> DEFAULT_CATEGORIES = Set.of("Books", "Electronics", "Clothing", "Stationery", "Others", "Bags", "Health and Beauty", "Womenswear", "Menswear", "Furniture", "Arts and crafts", "Home and kitchen", "Jewellery & watches", "Sporting goods");
  private static final Set<String> CONDITIONS = Set.of("New", "Good", "Fair", "Used: Like New", "Used: Good", "Used: Fair");
  private static final String LISTINGS = """
      SELECT l.*, a.name AS seller_name FROM listings l JOIN accounts a ON l.seller=a.id
      """;
  private static final String REQUESTS = """
      SELECT r.*, COALESCE(r.request_title,r.completed_title,l.title) AS title,
        COALESCE(r.request_image,l.image) AS image, COALESCE(r.request_category,r.completed_category,l.category) AS category,
        COALESCE(r.request_condition,r.completed_condition,l.condition_name) AS condition_name,
        COALESCE(r.request_description,l.description) AS description,
        l.seller, b.name AS buyer_name, s.name AS seller_name, moderator.name AS stopped_by_name
      FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
      JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
      LEFT JOIN accounts moderator ON moderator.id=r.stopped_by
      """;
  private final JdbcTemplate db;
  private final ObjectProvider<JavaMailSender> mailSender;
  @Value("${DONUT_EMAIL_DOMAIN:student.tarc.edu.my}") private String domain;
  @Value("${DONUT_DEV_OUTBOX:}") private String outbox;
  @Value("${DONUT_MAIL_FROM:}") private String mailFrom;

  public Donut(JdbcTemplate db, ObjectProvider<JavaMailSender> mailSender) { this.db = db; this.mailSender = mailSender; }
  public static void main(String[] args) { SpringApplication.run(Donut.class, args); }

  @Bean
  ApplicationRunner addTransactionReferenceColumns() {
    return args -> {
      Map<String, String> columns = Map.of(
          "completed_at", "DATETIME NULL",
          "completed_title", "VARCHAR(120) NULL",
          "completed_category", "VARCHAR(30) NULL",
          "completed_condition", "VARCHAR(20) NULL",
          "meetup_at", "DATETIME NULL",
          "meetup_proposed_by", "BIGINT NULL",
          "stop_reason", "VARCHAR(200) NULL",
          "stopped_by", "BIGINT NULL",
          "stopped_at", "DATETIME NULL");
      for (var column : columns.entrySet()) {
        Integer count = db.queryForObject("""
            SELECT COUNT(*) FROM information_schema.columns
            WHERE table_schema=DATABASE() AND table_name='purchase_requests' AND column_name=?
            """, Integer.class, column.getKey());
        if (count != null && count == 0) {
          db.execute("ALTER TABLE purchase_requests ADD COLUMN " + column.getKey() + " " + column.getValue());
        }
      }
    };
  }

  @Bean
  ApplicationRunner addFlowColumns() {
    return args -> {
      for (String[] column : List.of(
          new String[]{"purchase_requests","approved_at","DATETIME NULL"},
          new String[]{"purchase_requests","rejected_at","DATETIME NULL"},
          new String[]{"purchase_requests","request_title","VARCHAR(120) NULL"},
          new String[]{"purchase_requests","request_category","VARCHAR(30) NULL"},
          new String[]{"purchase_requests","request_condition","VARCHAR(20) NULL"},
          new String[]{"purchase_requests","request_description","VARCHAR(2000) NULL"},
          new String[]{"purchase_requests","request_image","MEDIUMTEXT NULL"},
          new String[]{"listings","removed_by","VARCHAR(16) NULL"},
          new String[]{"exchange_items","removed_by","VARCHAR(16) NULL"},
          new String[]{"exchange_matches","finished_one_at","DATETIME NULL"},
          new String[]{"exchange_matches","finished_two_at","DATETIME NULL"},
          new String[]{"pending_registrations","account_id","BIGINT NULL"},
          new String[]{"notifications","exchange_action_id","BIGINT NULL"},
          new String[]{"notifications","report_id","BIGINT NULL"},
          new String[]{"listing_reports","listing_title","VARCHAR(120) NULL"},
          new String[]{"exchange_moderation_actions","action","VARCHAR(16) NOT NULL DEFAULT 'Stopped'"})) {
        Integer count=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name=? AND column_name=?",Integer.class,column[0],column[1]);
        if (count != null && count == 0) db.execute("ALTER TABLE " + column[0] + " ADD COLUMN " + column[1] + " " + column[2]);
      }
      Integer cancelled=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='cancelled'",Integer.class);
      Integer resetNotNull=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='pending_password_resets' AND column_name='account_id' AND is_nullable='NO'",Integer.class);
      if (resetNotNull != null && resetNotNull > 0) db.execute("ALTER TABLE pending_password_resets MODIFY account_id BIGINT NULL");
      if (cancelled != null && cancelled == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN cancelled BOOLEAN NOT NULL DEFAULT FALSE");
      Integer removed=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='removed'",Integer.class);
      if (removed != null && removed == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN removed BOOLEAN NOT NULL DEFAULT FALSE");
      db.update("""
          INSERT INTO exchange_matches(item_one,item_two,user_one,user_two,decision_one,decision_two,status)
          SELECT a.id,b.id,a.owner,b.owner,'Accepted','Accepted','Confirmed'
          FROM exchange_items a JOIN exchange_items b ON b.id=a.contribution AND b.contribution=a.id
          WHERE a.id<b.id AND a.owner<>b.owner AND a.recipient=b.owner AND b.recipient=a.owner
            AND a.cancelled=FALSE AND b.cancelled=FALSE AND a.removed=FALSE AND b.removed=FALSE
            AND NOT EXISTS (SELECT 1 FROM exchange_matches m WHERE (m.item_one=a.id AND m.item_two=b.id) OR (m.item_one=b.id AND m.item_two=a.id))
          """);
      db.update("""
          INSERT INTO listing_reports(listing_id,listing_title,reason,status)
          SELECT l.id,l.title,'Reported before detailed reasons were recorded','Pending' FROM listings l
          WHERE l.reported=TRUE AND NOT EXISTS (SELECT 1 FROM listing_reports r WHERE r.listing_id=l.id)
          """);
    };
  }

  @Bean
  ApplicationRunner addDeletedAccountColumn() {
    return args -> {
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM information_schema.columns
          WHERE table_schema=DATABASE() AND table_name='accounts' AND column_name='deleted'
          """, Integer.class);
      if (count != null && count == 0) {
        db.execute("ALTER TABLE accounts ADD COLUMN deleted BOOLEAN NOT NULL DEFAULT FALSE");
      }
    };
  }

  @Bean
  ApplicationRunner addAccountDates() {
    return args -> {
      for (String column : List.of("created_at", "last_login_at")) {
        Integer count = db.queryForObject("""
            SELECT COUNT(*) FROM information_schema.columns
            WHERE table_schema=DATABASE() AND table_name='accounts' AND column_name=?
            """, Integer.class, column);
        if (count != null && count == 0) {
          db.execute("ALTER TABLE accounts ADD COLUMN " + column + " DATETIME NULL");
          if ("created_at".equals(column)) {
            db.execute("ALTER TABLE accounts MODIFY COLUMN created_at DATETIME NULL DEFAULT CURRENT_TIMESTAMP");
          }
        }
      }
    };
  }

  @Bean
  ApplicationRunner addListingCreatedDate() {
    return args -> {
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM information_schema.columns
          WHERE table_schema=DATABASE() AND table_name='listings' AND column_name='created_at'
          """, Integer.class);
      if (count != null && count == 0) {
        db.execute("ALTER TABLE listings ADD COLUMN created_at DATETIME NULL");
        db.execute("ALTER TABLE listings MODIFY COLUMN created_at DATETIME NULL DEFAULT CURRENT_TIMESTAMP");
      }
    };
  }

  @Bean
  ApplicationRunner addListingModerationNotificationColumn() {
    return args -> {
      Integer count=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='notifications' AND column_name='listing_action_id'",Integer.class);
      if(count != null && count==0) db.execute("ALTER TABLE notifications ADD COLUMN listing_action_id BIGINT NULL");
    };
  }

  @Bean
  ApplicationRunner seedCategories() {
    return args -> {
      Integer seeded=db.queryForObject("SELECT COUNT(*) FROM category_seed_state WHERE id=1",Integer.class);
      if (seeded != null && seeded > 0) return;
      for (String name : DEFAULT_CATEGORIES) db.update("INSERT IGNORE INTO categories(name) VALUES(?)",name);
      db.update("INSERT IGNORE INTO categories(name) SELECT DISTINCT TRIM(category) FROM listings WHERE category IS NOT NULL AND TRIM(category)<>'' AND LOWER(TRIM(category))<>'all' AND CHAR_LENGTH(TRIM(category))<=30");
      db.update("UPDATE categories SET suggest_percent=CASE WHEN name='Books' THEN 75 WHEN name='Electronics' THEN 80 WHEN name IN ('Clothing','Womenswear','Menswear') THEN 60 ELSE 70 END");
      db.update("INSERT IGNORE INTO category_seed_state(id) VALUES(1)");
    };
  }

  @Bean
  ApplicationRunner seedConditionRates() {
    return args -> {
      db.update("INSERT IGNORE INTO condition_rates(name,suggest_percent) VALUES ('New',100),('Used: Like New',90),('Used: Good',80),('Used: Fair',60)");
    };
  }

  @Bean
  ApplicationRunner addExchangeImageColumn() {
    return args -> {
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM information_schema.columns
          WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='image'
          """, Integer.class);
      if (count != null && count == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN image MEDIUMTEXT NULL");
    };
  }

  @Bean
  ApplicationRunner addExchangeRemovedColumn() {
    return args -> {
      Integer count = db.queryForObject("""
          SELECT COUNT(*) FROM information_schema.columns
          WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='removed'
          """, Integer.class);
      if (count != null && count == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN removed BOOLEAN NOT NULL DEFAULT FALSE");
    };
  }

  @Bean
  ApplicationRunner addExchangeWaitingColumn() {
    return args -> {
      Integer count = db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='waiting'", Integer.class);
      if (count != null && count == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN waiting BOOLEAN NOT NULL DEFAULT FALSE");
    };
  }

  @Bean
  ApplicationRunner addExchangeCancelledColumn() {
    return args -> {
      Integer count = db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='exchange_items' AND column_name='cancelled'", Integer.class);
      if (count != null && count == 0) db.execute("ALTER TABLE exchange_items ADD COLUMN cancelled BOOLEAN NOT NULL DEFAULT FALSE");
    };
  }

  @Bean
  ApplicationRunner grandfatherExistingConversations() {
    return args -> db.update("""
      INSERT IGNORE INTO message_requests(user_one,user_two,sender,status)
      SELECT c.user_one,c.user_two,c.user_one,'Accepted' FROM chats c
      WHERE EXISTS(SELECT 1 FROM chat_messages m WHERE m.chat_id=c.id)
      """);
  }

  @Bean
  ApplicationRunner addProfileImageColumn() {
    return args -> {
      Integer count=db.queryForObject("SELECT COUNT(*) FROM information_schema.columns WHERE table_schema=DATABASE() AND table_name='accounts' AND column_name='profile_image'",Integer.class);
      if(count != null && count==0) db.execute("ALTER TABLE accounts ADD COLUMN profile_image MEDIUMTEXT NULL");
    };
  }

  @Bean
  ApplicationRunner administrator(@Value("${DONUT_ADMIN_EMAIL:}") String email,
                                  @Value("${DONUT_ADMIN_PASSWORD:}") String password) {
    return args -> {
      if (email.isBlank() && password.isBlank()) return;
      if (!email.matches("[^@\\s]+@[^@\\s]+") || password.length() < 12) {
        throw new IllegalArgumentException("Configure an admin email and a password of at least 12 characters.");
      }
      db.update("""
          INSERT INTO accounts(name,email,password_hash,verified,role) VALUES('Administrator',?,?,TRUE,'ADMIN')
          ON DUPLICATE KEY UPDATE email=accounts.email
          """, email.toLowerCase(Locale.ROOT), hash(password));
    };
  }

  private static class InvalidVerificationCode extends RuntimeException {}

  @ExceptionHandler(InvalidVerificationCode.class)
  ResponseEntity<Map<String,Object>> invalidVerificationCode(InvalidVerificationCode ex) {
    return ResponseEntity.badRequest().body(Map.of("error","The verification code is invalid or expired."));
  }

  @ExceptionHandler(ResponseStatusException.class)
  ResponseEntity<Map<String, Object>> error(ResponseStatusException ex) {
    return ResponseEntity.status(ex.getStatusCode()).body(Map.of("error", ex.getReason()));
  }

  @PostMapping("/register")
  @Transactional
  public Map<String, Object> register(@RequestBody Map<String, Object> input) {
    String email = email(input);
    if (!email.matches("[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@" + java.util.regex.Pattern.quote(domain))) {
      throw bad("Use your @" + domain + " institutional email.");
    }
    String password = required(input, "password", 128);
    if (password.length() < 8) throw bad("Use at least 8 characters for your password.");
    String name=required(input,"name",100);
    var accounts=db.queryForList("SELECT id,verified,suspended,deleted,role FROM accounts WHERE email=?",email);
    if (!accounts.isEmpty()) {
      var existing=accounts.getFirst();
      if (exchangeRemoved(existing.get("verified")) || exchangeRemoved(existing.get("suspended")) || exchangeRemoved(existing.get("deleted")) || !"STUDENT".equals(existing.get("role")))
        throw bad("This email is already registered.");
    }
    db.update("DELETE FROM pending_registrations WHERE expires_at < NOW() - INTERVAL 1 DAY");
    Integer recent=db.queryForObject("SELECT COUNT(*) FROM pending_registrations WHERE email=? AND last_sent_at>NOW()-INTERVAL 1 MINUTE",Integer.class,email);
    if (recent != null && recent >= 3) throw bad("Too many verification requests. Please wait one minute.");
    String token=randomHex(32), code=String.format("%06d",RANDOM.nextInt(1_000_000));
    db.update("INSERT INTO pending_registrations(token_hash,email,name,password_hash,code_hash,expires_at) VALUES(?,?,?,?,?,NOW()+INTERVAL 10 MINUTE)",tokenHash(token),email,name,hash(password),hash(code));
    sendCode(email,code);
    return Map.of("email",email,"registrationId",token);
  }

  @PostMapping("/verify")
  @Transactional(noRollbackFor = InvalidVerificationCode.class)
  public Map<String, Object> verify(@RequestBody Map<String, Object> input) {
    String email=email(input), token=required(input,"registrationId",64), code=required(input,"code",6);
    var rows=db.queryForList("SELECT * FROM pending_registrations WHERE token_hash=? AND email=? AND expires_at>NOW() FOR UPDATE",tokenHash(token),email);
    if(rows.isEmpty()) throw bad("The verification code is invalid or expired. Please sign up again.");
    var pending=rows.getFirst();
    if (((Number)pending.get("attempts")).intValue() >= 5) throw bad("Too many incorrect codes. Request a new code.");
    if(!matches(code,(String)pending.get("code_hash"))) {
      db.update("UPDATE pending_registrations SET attempts=attempts+1 WHERE token_hash=?",tokenHash(token));
      throw new InvalidVerificationCode();
    }
    if (pending.get("account_id") != null) {
      long existingId=id(pending,"account_id");
      int updated=db.update("UPDATE accounts SET verified=TRUE,code_hash=NULL,code_until=NULL WHERE id=? AND email=? AND role='STUDENT' AND verified=FALSE AND suspended=FALSE AND deleted=FALSE",existingId,email);
      if (updated != 1) throw bad("This account has changed. Please sign in again.");
      db.update("DELETE FROM pending_registrations WHERE email=?",email);
      return Map.of("verified",true);
    }
    var existing=db.queryForList("SELECT id,verified,suspended,deleted,role FROM accounts WHERE email=? FOR UPDATE",email);
    if (!existing.isEmpty()) {
      var old=existing.getFirst();
      if(exchangeRemoved(old.get("verified")) || exchangeRemoved(old.get("suspended")) || exchangeRemoved(old.get("deleted")) || !"STUDENT".equals(old.get("role")))
        throw bad("This email is already registered.");
      long oldId=id(old,"id");
      db.update("DELETE FROM sessions WHERE account_id=?",oldId);
      db.update("UPDATE accounts SET name=?,password_hash=?,verified=TRUE,code_hash=NULL,code_until=NULL WHERE id=?",pending.get("name"),pending.get("password_hash"),oldId);
      db.update("DELETE FROM pending_registrations WHERE email=?",email);
      return Map.of("verified",true);
    }
    try {
      db.update("INSERT INTO accounts(name,email,password_hash,verified,role) VALUES(?,?,?,TRUE,'STUDENT')",pending.get("name"),email,pending.get("password_hash"));
    } catch(DuplicateKeyException ex) {
      throw bad("This email is already registered.");
    }
    db.update("DELETE FROM pending_registrations WHERE email=?",email);
    return Map.of("verified",true);
  }

  @PostMapping("/resend")
  @Transactional
  public Map<String, Object> resend(@RequestBody Map<String, Object> input) {
    String email=email(input), token=required(input,"registrationId",64);
    var rows=db.queryForList("SELECT * FROM pending_registrations WHERE token_hash=? AND email=? FOR UPDATE",tokenHash(token),email);
    if(rows.isEmpty()) throw bad("Registration expired. Please sign up again.");
    String code=String.format("%06d",RANDOM.nextInt(1_000_000));
    int updated=db.update("UPDATE pending_registrations SET code_hash=?,expires_at=NOW()+INTERVAL 10 MINUTE,last_sent_at=NOW(),attempts=0 WHERE token_hash=? AND last_sent_at<NOW()-INTERVAL 1 MINUTE",hash(code),tokenHash(token));
    if(updated==0) throw bad("Wait one minute before requesting another code.");
    sendCode(email,code);
    return Map.of("email",email);
  }

  @PostMapping("/support/request-code")
  @Transactional
  public Map<String,Object> supportRequestCode(@RequestBody Map<String,Object> input) {
    String address=email(input);
    if (!address.matches("[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@" + java.util.regex.Pattern.quote(domain))) throw bad("Use your @"+domain+" institutional email.");
    Integer recent=db.queryForObject("SELECT COUNT(*) FROM support_verifications WHERE email=? AND created_at>NOW()-INTERVAL 1 MINUTE",Integer.class,address);
    if (recent != null && recent>=3) throw bad("Too many requests. Please wait one minute.");
    db.update("DELETE FROM support_verifications WHERE expires_at<NOW()-INTERVAL 1 DAY");
    String token=randomHex(32), code=String.format("%06d",RANDOM.nextInt(1_000_000));
    db.update("INSERT INTO support_verifications(token_hash,email,code_hash,expires_at) VALUES(?,?,?,NOW()+INTERVAL 10 MINUTE)",tokenHash(token),address,hash(code));
    sendCode(address,code);
    return Map.of("verificationId",token);
  }

  @PostMapping("/support/tickets")
  @Transactional(noRollbackFor = InvalidVerificationCode.class)
  public Map<String,Object> createSupportTicket(@RequestBody Map<String,Object> input) {
    String address=email(input), token=required(input,"verificationId",64), code=required(input,"code",6);
    String subject=required(input,"subject",120), message=required(input,"message",2000);
    var rows=db.queryForList("SELECT * FROM support_verifications WHERE token_hash=? AND email=? AND expires_at>NOW() FOR UPDATE",tokenHash(token),address);
    if (rows.isEmpty()) throw bad("The verification code is invalid or expired. Request a new code.");
    var pending=rows.getFirst();
    if (((Number)pending.get("attempts")).intValue()>=5) throw bad("Too many incorrect codes. Request a new code.");
    if (!matches(code,(String)pending.get("code_hash"))) {
      db.update("UPDATE support_verifications SET attempts=attempts+1 WHERE token_hash=?",tokenHash(token));
      throw new InvalidVerificationCode();
    }
    db.update("INSERT INTO support_tickets(email,subject,message) VALUES(?,?,?)",address,subject,message);
    Long ticketId=db.queryForObject("SELECT LAST_INSERT_ID()",Long.class);
    db.update("DELETE FROM support_verifications WHERE token_hash=?",tokenHash(token));
    return Map.of("id",ticketId);
  }

  @GetMapping("/admin/support")
  public List<Map<String,Object>> adminSupport(@RequestHeader("Authorization") String auth) {
    requireAdmin(account(auth));
    return db.queryForList("SELECT t.*,a.name AS responder_name FROM support_tickets t LEFT JOIN accounts a ON a.id=t.responder_id ORDER BY t.id DESC");
  }

  @PostMapping("/admin/support/{ticketId}/reply")
  @Transactional
  public Map<String,Object> replySupport(@RequestHeader("Authorization") String auth, @PathVariable long ticketId, @RequestBody Map<String,Object> input) {
    var admin=account(auth); requireAdmin(admin);
    String reply=required(input,"reply",2000);
    var rows=db.queryForList("SELECT * FROM support_tickets WHERE id=? FOR UPDATE",ticketId);
    if (rows.isEmpty()) throw bad("Support request not found.");
    var ticket=rows.getFirst();
    if (!"Open".equals(ticket.get("status"))) throw bad("This request has already been answered.");
    db.update("UPDATE support_tickets SET status='Answered',response=?,responder_id=?,responded_at=NOW() WHERE id=?",reply,id(admin,"id"),ticketId);
    sendSupportReply((String)ticket.get("email"),ticketId,reply);
    return Map.of("ok",true);
  }

  @PostMapping("/password-reset/request")
  @Transactional
  public Map<String,Object> requestPasswordReset(@RequestBody Map<String,Object> input) {
    String address=email(input);
    if (!address.matches("[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@" + java.util.regex.Pattern.quote(domain))) throw bad("Use your @"+domain+" institutional email.");
    String token=randomHex(32);
    db.update("DELETE FROM pending_password_resets WHERE expires_at<NOW()-INTERVAL 1 DAY");
    var users=db.queryForList("SELECT id FROM accounts WHERE email=? AND role='STUDENT' AND verified=TRUE AND suspended=FALSE AND deleted=FALSE",address);
    Integer recent=db.queryForObject("SELECT COUNT(*) FROM pending_password_resets WHERE email=? AND created_at>NOW()-INTERVAL 1 MINUTE",Integer.class,address);
    if (recent != null && recent>=3) throw bad("Too many requests. Please wait one minute.");
    String code=String.format("%06d",RANDOM.nextInt(1_000_000));
    Long userId=users.isEmpty() ? null : id(users.getFirst(),"id");
    db.update("INSERT INTO pending_password_resets(token_hash,account_id,email,code_hash,expires_at) VALUES(?,?,?,?,NOW()+INTERVAL 10 MINUTE)",tokenHash(token),userId,address,hash(code));
    if (userId != null) sendCode(address,code);
    return Map.of("resetId",token);
  }

  @PostMapping("/password-reset/confirm")
  @Transactional(noRollbackFor = InvalidVerificationCode.class)
  public Map<String,Object> confirmPasswordReset(@RequestBody Map<String,Object> input) {
    String address=email(input), token=required(input,"resetId",64), code=required(input,"code",6), password=required(input,"newPassword",128);
    if (password.length()<8) throw bad("Use at least 8 characters for your password.");
    var rows=db.queryForList("SELECT * FROM pending_password_resets WHERE token_hash=? AND email=? AND expires_at>NOW() FOR UPDATE",tokenHash(token),address);
    if (rows.isEmpty()) throw bad("The verification code is invalid or expired. Request a new code.");
    var pending=rows.getFirst();
    if (((Number)pending.get("attempts")).intValue()>=5) throw bad("Too many incorrect codes. Request a new code.");
    if (pending.get("account_id")==null || !matches(code,(String)pending.get("code_hash"))) {
      db.update("UPDATE pending_password_resets SET attempts=attempts+1 WHERE token_hash=?",tokenHash(token));
      throw new InvalidVerificationCode();
    }
    long userId=id(pending,"account_id");
    if (db.update("UPDATE accounts SET password_hash=? WHERE id=? AND email=? AND role='STUDENT' AND verified=TRUE AND suspended=FALSE AND deleted=FALSE",hash(password),userId,address)!=1) throw bad("This account is unavailable. Contact an administrator.");
    db.update("DELETE FROM sessions WHERE account_id=?",userId);
    db.update("DELETE FROM pending_password_resets WHERE account_id=?",userId);
    db.update("DELETE FROM pending_email_changes WHERE account_id=?",userId);
    return Map.of("ok",true);
  }

  @PostMapping("/login")
  @Transactional
  public Map<String, Object> login(@RequestBody Map<String, Object> input) {
    var rows = db.queryForList("SELECT * FROM accounts WHERE email=? FOR UPDATE", email(input));
    if (rows.isEmpty() || !matches(required(input, "password", 128), (String) rows.getFirst().get("password_hash"))) {
      throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Email or password is incorrect.");
    }
    var user = rows.getFirst();
    if (Boolean.TRUE.equals(user.get("suspended"))) throw forbidden("This account is suspended.");
    if (!Boolean.TRUE.equals(user.get("verified"))) {
      if (!"STUDENT".equals(user.get("role"))) throw forbidden("Verify your institutional email.");
      String address=(String)user.get("email");
      Integer recent=db.queryForObject("SELECT COUNT(*) FROM pending_registrations WHERE email=? AND last_sent_at>NOW()-INTERVAL 1 MINUTE",Integer.class,address);
      if (recent != null && recent >= 3) throw bad("Too many verification requests. Please wait one minute.");
      String token=randomHex(32), code=String.format("%06d",RANDOM.nextInt(1_000_000));
      db.update("INSERT INTO pending_registrations(token_hash,account_id,email,name,password_hash,code_hash,expires_at) VALUES(?,?,?,?,?,?,NOW()+INTERVAL 10 MINUTE)",tokenHash(token),id(user,"id"),address,user.get("name"),user.get("password_hash"),hash(code));
      sendCode(address,code);
      return Map.of("verificationRequired",true,"registrationId",token);
    }
    String token = randomHex(32);
    db.update("UPDATE accounts SET last_login_at=NOW() WHERE id=?", id(user,"id"));
    db.update("INSERT INTO sessions VALUES(?,?,NOW()+INTERVAL 1 DAY)", tokenHash(token), id(user, "id"));
    return Map.of("token", token, "user", Map.of(
        "id", user.get("id"), "name", user.get("name"), "email", user.get("email"), "role", user.get("role")));
  }

  @GetMapping("/profile/picture")
  public Map<String,Object> getProfilePicture(@RequestHeader("Authorization") String auth) {
    long user=id(account(auth),"id");
    String image=db.queryForObject("SELECT profile_image FROM accounts WHERE id=?",String.class,user);
    return Map.of("image",Objects.toString(image,""));
  }

  @PutMapping("/profile/picture")
  @Transactional
  public Map<String,Object> setProfilePicture(@RequestHeader("Authorization") String auth,@RequestBody Map<String,Object> input) {
    long user=id(account(auth),"id");
    String image=exchangeImage(input,true);
    db.update("UPDATE accounts SET profile_image=? WHERE id=?",image,user);
    return Map.of("ok",true);
  }

  @DeleteMapping("/profile/picture")
  @Transactional
  public Map<String,Object> deleteProfilePicture(@RequestHeader("Authorization") String auth) {
    long user=id(account(auth),"id");
    db.update("UPDATE accounts SET profile_image=NULL WHERE id=?",user);
    return Map.of("ok",true);
  }

  @PostMapping("/change-password")
  @Transactional
  public Map<String, Object> changePassword(@RequestHeader("Authorization") String auth,
      @RequestBody Map<String, Object> input) {
    long userId = id(account(auth), "id");
    var user = db.queryForMap("SELECT password_hash,role FROM accounts WHERE id=? FOR UPDATE", userId);
    String session = tokenHash(bearer(auth));
    Integer active = db.queryForObject("SELECT COUNT(*) FROM sessions WHERE token=? AND account_id=? AND expires_at>NOW()",
        Integer.class, session, userId);
    if (active == null || active == 0) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Sign in to continue.");
    String current = required(input, "currentPassword", 128);
    String next = required(input, "newPassword", 128);
    if (!matches(current, (String) user.get("password_hash"))) throw bad("Current password is incorrect.");
    int minimum = "ADMIN".equals(user.get("role")) ? 12 : 8;
    if (next.length() < minimum) throw bad("Use at least " + minimum + " characters for your new password.");
    if (matches(next, (String) user.get("password_hash"))) throw bad("Choose a different password.");
    db.update("UPDATE accounts SET password_hash=? WHERE id=?", hash(next), userId);
    db.update("DELETE FROM sessions WHERE account_id=? AND token<>?", userId, session);
    return Map.of("ok", true);
  }

  @PutMapping("/profile/name")
  @Transactional
  public Map<String,Object> changeProfileName(@RequestHeader("Authorization") String auth, @RequestBody Map<String,Object> input) {
    var user=account(auth);
    requireStudent(user);
    String name=required(input,"name",100);
    db.update("UPDATE accounts SET name=? WHERE id=? AND role='STUDENT'",name,id(user,"id"));
    return Map.of("name",name);
  }

  @PostMapping("/profile/email/request")
  @Transactional
  public Map<String,Object> requestEmailChange(@RequestHeader("Authorization") String auth, @RequestBody Map<String,Object> input) {
    var actor=account(auth); requireStudent(actor);
    long userId=id(actor,"id");
    String address=email(input);
    if (!address.matches("[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@" + java.util.regex.Pattern.quote(domain))) throw bad("Use your @"+domain+" institutional email.");
    var user=db.queryForMap("SELECT email,password_hash FROM accounts WHERE id=? FOR UPDATE",userId);
    if (!matches(required(input,"password",128),(String)user.get("password_hash"))) throw forbidden("Current password is incorrect.");
    if (address.equals(user.get("email"))) throw bad("Choose a different campus email.");
    if (!db.queryForList("SELECT id FROM accounts WHERE email=?",address).isEmpty()) throw bad("This email is already registered.");
    var pending=db.queryForList("SELECT last_sent_at FROM pending_email_changes WHERE account_id=? AND last_sent_at>NOW()-INTERVAL 1 MINUTE",userId);
    if (!pending.isEmpty()) throw bad("Wait one minute before requesting another code.");
    String code=String.format("%06d",RANDOM.nextInt(1_000_000));
    db.update("INSERT INTO pending_email_changes(account_id,new_email,code_hash,expires_at,last_sent_at,attempts) VALUES(?,?,?,NOW()+INTERVAL 10 MINUTE,NOW(),0) ON DUPLICATE KEY UPDATE new_email=VALUES(new_email),code_hash=VALUES(code_hash),expires_at=VALUES(expires_at),last_sent_at=NOW(),attempts=0",userId,address,hash(code));
    sendCode(address,code);
    return Map.of("email",address);
  }

  @PostMapping("/profile/email/verify")
  @Transactional(noRollbackFor = InvalidVerificationCode.class)
  public Map<String,Object> verifyEmailChange(@RequestHeader("Authorization") String auth, @RequestBody Map<String,Object> input) {
    var actor=account(auth); requireStudent(actor);
    long userId=id(actor,"id");
    String code=required(input,"code",6);
    var rows=db.queryForList("SELECT * FROM pending_email_changes WHERE account_id=? AND expires_at>NOW() FOR UPDATE",userId);
    if (rows.isEmpty()) throw bad("The verification code is invalid or expired. Request a new code.");
    var pending=rows.getFirst();
    if (((Number)pending.get("attempts")).intValue() >= 5) throw bad("Too many incorrect codes. Request a new code.");
    if (!matches(code,(String)pending.get("code_hash"))) {
      db.update("UPDATE pending_email_changes SET attempts=attempts+1 WHERE account_id=?",userId);
      throw new InvalidVerificationCode();
    }
    String address=(String)pending.get("new_email");
    try { db.update("UPDATE accounts SET email=?,verified=TRUE WHERE id=?",address,userId); }
    catch (DuplicateKeyException ex) { throw bad("This email is already registered."); }
    db.update("DELETE FROM pending_email_changes WHERE account_id=?",userId);
    db.update("DELETE FROM pending_registrations WHERE account_id=?",userId);
    db.update("DELETE FROM sessions WHERE account_id=? AND token<>?",userId,tokenHash(bearer(auth)));
    return Map.of("email",address);
  }

  @PostMapping("/logout")
  public Map<String, Object> logout(@RequestHeader("Authorization") String auth) {
    db.update("DELETE FROM sessions WHERE token=?", tokenHash(bearer(auth)));
    return Map.of("ok", true);
  }

  @GetMapping("/listings")
  public List<Map<String, Object>> listings(@RequestHeader("Authorization") String auth,
      @RequestParam(defaultValue="all") String view) {
    var user = account(auth);
    return switch (view) {
      case "mine" -> db.queryForList("""
          SELECT l.*,a.name AS seller_name, EXISTS(SELECT 1 FROM purchase_requests r WHERE r.listing_id=l.id AND r.status='Pending') AS has_pending_requests
          FROM listings l JOIN accounts a ON l.seller=a.id
          WHERE l.seller=? AND l.status<>'Removed' ORDER BY l.id DESC
          """, id(user,"id"));
      case "admin" -> {
        requireAdmin(user);
        yield db.queryForList(LISTINGS + " ORDER BY l.reported DESC,l.id DESC");
      }
      default -> db.queryForList(LISTINGS + " WHERE l.status='Available' AND a.suspended=FALSE ORDER BY l.id DESC");
    };
  }

  @GetMapping("/saved-listings")
  public List<Map<String, Object>> savedListings(@RequestHeader("Authorization") String auth) {
    return db.queryForList("SELECT listing_id AS id FROM saved_listings WHERE account_id=? ORDER BY created_at DESC", id(account(auth), "id"));
  }

  @PostMapping("/saved-listings/{listingId}")
  @Transactional
  public Map<String, Object> saveListingForUser(@RequestHeader("Authorization") String auth, @PathVariable long listingId) {
    long userId = id(account(auth), "id");
    var listings = db.queryForList(LISTINGS + " WHERE l.id=? AND l.status='Available' AND a.suspended=FALSE", listingId);
    if (listings.isEmpty()) throw bad("This listing is no longer available.");
    db.update("INSERT INTO saved_listings(account_id,listing_id) VALUES(?,?) ON DUPLICATE KEY UPDATE listing_id=listing_id", userId, listingId);
    return Map.of("ok", true);
  }

  @DeleteMapping("/saved-listings/{listingId}")
  @Transactional
  public Map<String, Object> unsaveListingForUser(@RequestHeader("Authorization") String auth, @PathVariable long listingId) {
    long userId = id(account(auth), "id");
    db.update("DELETE FROM saved_listings WHERE account_id=? AND listing_id=?", userId, listingId);
    return Map.of("ok", true);
  }

  private Map<String,Object> categoryChoice(Map<String,Object> input, boolean lock) {
    String category=required(input,"category",30);
    var rows=db.queryForList("SELECT id,name,suggest_percent FROM categories WHERE name=?" + (lock ? " FOR UPDATE" : ""),category);
    if (rows.isEmpty()) throw bad("This category is no longer available. Please choose another category.");
    return rows.getFirst();
  }

  private String validCategoryName(Map<String,Object> input) {
    String name=required(input,"name",30);
    if (name.equalsIgnoreCase("All")) throw bad("Choose a name other than All.");
    return name;
  }

  private int categoryPercentage(Map<String,Object> input, int fallback) {
    Object raw=input.get("suggestPercent");
    if (raw == null) return fallback;
    if (!(raw instanceof Number number) || number.doubleValue() != Math.rint(number.doubleValue()) || number.doubleValue() < 0 || number.doubleValue() > 100)
      throw bad("Suggestion percentage must be a whole number from 0 to 100.");
    return number.intValue();
  }

  @GetMapping("/admin/condition-rates")
  public List<Map<String,Object>> conditionRates(@RequestHeader("Authorization") String auth) {
    requireAdmin(account(auth));
    return db.queryForList("SELECT name,suggest_percent FROM condition_rates ORDER BY FIELD(name,'New','Used: Like New','Used: Good','Used: Fair')");
  }

  @PutMapping("/admin/condition-rates")
  @Transactional
  public Map<String,Object> updateConditionRate(@RequestHeader("Authorization") String auth,@RequestBody Map<String,Object> input) {
    requireAdmin(account(auth));
    String condition=required(input,"condition",20);
    if (!Set.of("New","Used: Like New","Used: Good","Used: Fair").contains(condition)) throw bad("Select a valid condition.");
    if (!input.containsKey("suggestPercent") || input.get("suggestPercent")==null) throw bad("Enter a suggestion percentage.");
    int percent=categoryPercentage(input,0);
    if (db.queryForList("SELECT name FROM condition_rates WHERE name=? FOR UPDATE",condition).isEmpty()) throw bad("Condition not found.");
    db.update("UPDATE condition_rates SET suggest_percent=? WHERE name=?",percent,condition);
    return Map.of("ok",true);
  }

  @GetMapping("/categories")
  public List<Map<String,Object>> categories(@RequestHeader("Authorization") String auth) {
    account(auth);
    return db.queryForList("SELECT id,name FROM categories ORDER BY name");
  }

  @GetMapping("/admin/categories")
  public List<Map<String,Object>> adminCategories(@RequestHeader("Authorization") String auth) {
    requireAdmin(account(auth));
    return db.queryForList("SELECT c.id,c.name,c.suggest_percent,(SELECT COUNT(*) FROM listings l WHERE CONVERT(l.category USING utf8mb4) COLLATE utf8mb4_unicode_ci=c.name) AS listing_count FROM categories c ORDER BY c.name");
  }

  @PostMapping("/admin/categories")
  @Transactional
  public Map<String,Object> createCategory(@RequestHeader("Authorization") String auth,@RequestBody Map<String,Object> input) {
    requireAdmin(account(auth));
    String name=validCategoryName(input);
    int percent=categoryPercentage(input,70);
    try { db.update("INSERT INTO categories(name,suggest_percent) VALUES(?,?)",name,percent); }
    catch (DuplicateKeyException ex) { throw bad("This category already exists."); }
    return Map.of("ok",true);
  }

  @PutMapping("/admin/categories/{categoryId}")
  @Transactional
  public Map<String,Object> renameCategory(@RequestHeader("Authorization") String auth,@PathVariable long categoryId,@RequestBody Map<String,Object> input) {
    requireAdmin(account(auth));
    String name=validCategoryName(input);
    var rows=db.queryForList("SELECT name,suggest_percent FROM categories WHERE id=? FOR UPDATE",categoryId);
    if(rows.isEmpty()) throw bad("Category not found.");
    String old=(String)rows.getFirst().get("name");
    int percent=categoryPercentage(input,((Number)rows.getFirst().get("suggest_percent")).intValue());
    try { db.update("UPDATE categories SET name=?,suggest_percent=? WHERE id=?",name,percent,categoryId); }
    catch (DuplicateKeyException ex) { throw bad("This category already exists."); }
    if (!old.equals(name)) {
      db.update("UPDATE listings SET category=? WHERE category=?",name,old);
      db.update("UPDATE purchase_requests SET completed_category=? WHERE completed_category=?",name,old);
    }
    return Map.of("ok",true);
  }

  @DeleteMapping("/admin/categories/{categoryId}")
  @Transactional
  public Map<String,Object> deleteCategory(@RequestHeader("Authorization") String auth,@PathVariable long categoryId) {
    requireAdmin(account(auth));
    var rows=db.queryForList("SELECT name FROM categories WHERE id=? FOR UPDATE",categoryId);
    if(rows.isEmpty()) throw bad("Category not found.");
    String name=(String)rows.getFirst().get("name");
    Integer uses=db.queryForObject("SELECT (SELECT COUNT(*) FROM listings WHERE category=?) + (SELECT COUNT(*) FROM purchase_requests WHERE completed_category=?)",Integer.class,name,name);
    if(uses != null && uses > 0) throw bad("This category is used by listings or transaction history. Rename it instead.");
    db.update("DELETE FROM categories WHERE id=?",categoryId);
    return Map.of("ok",true);
  }

  @PostMapping("/listings")
  @Transactional
  public Map<String, Object> saveListing(@RequestHeader("Authorization") String auth,
      @RequestBody Map<String, Object> input) {
    var actor = account(auth);
    long seller = id(actor, "id");
    if ("ADMIN".equals(actor.get("role"))) throw forbidden("Only the seller can create or edit their listing.");
    String title = required(input, "title", 120);
    String category = (String) categoryChoice(input, true).get("name");
    String condition = choice(input, "condition", CONDITIONS);
    String description = required(input, "description", 2000);
    String meetup = required(input, "meetup", 120);
    BigDecimal price = money(input, "price");
    String image;
    if (input.get("images") instanceof List<?> images) {
      if (images.isEmpty()) throw bad("Add at least one photo of your item.");
      if (images.size() > 4) throw bad("Choose up to 4 images.");
      List<String> validated = new ArrayList<>();
      for (Object entry : images) {
        if (!(entry instanceof String photo) || photo.length() > 2_800_000 ||
            !photo.matches("data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+")) {
          throw bad("Each image must be JPEG, PNG or WebP and smaller than 2 MB.");
        }
        validated.add("\"" + photo + "\"");
      }
      image = "[" + String.join(",", validated) + "]";
    } else {
      image = Objects.toString(input.get("image"), "");
      if (image.isBlank()) throw bad("Add at least one photo of your item.");
      if (!image.isEmpty() && (image.length() > 2_800_000 || !image.matches("data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+"))) {
        throw bad("Choose a JPEG, PNG or WebP image smaller than 2 MB.");
      }
    }
    String status = choice(input, "status", Set.of("Available", "Hidden"));
    if (input.get("id") instanceof Number number) {
      var current=listingForUpdate(number.longValue());
      if (id(current,"seller") != seller) throw forbidden("This listing belongs to another seller.");
      Integer pending=db.queryForObject("SELECT COUNT(*) FROM purchase_requests WHERE listing_id=? AND status='Pending'",Integer.class,number.longValue());
      if (pending != null && pending > 0) throw bad("This listing has pending purchase requests. Resolve them before editing the item.");
      int updated = db.update("""
          UPDATE listings SET title=?,category=?,condition_name=?,description=?,meetup=?,price=?,image=?,status=?
          WHERE id=? AND seller=? AND status IN ('Available','Hidden')
          """, title, category, condition, description, meetup, price, image, status, number.longValue(), seller);
      if (updated != 1) throw bad("This listing can no longer be edited.");
    } else {
      db.update("""
          INSERT INTO listings(seller,title,category,condition_name,description,meetup,price,image,status)
          VALUES(?,?,?,?,?,?,?,?,?)
          """, seller, title, category, condition, description, meetup, price, image, status);
    }
    return Map.of("ok", true);
  }

  @DeleteMapping("/listings/{id}")
  @Transactional
  public Map<String, Object> removeListing(@RequestHeader("Authorization") String auth, @PathVariable long id, @RequestBody(required=false) Map<String,Object> input) {
    var user = account(auth);
    var listing = listingForUpdate(id);
    if (!"ADMIN".equals(user.get("role")) && id(user,"id") != id(listing,"seller")) throw forbidden("This listing belongs to another seller.");
    if ("ADMIN".equals(user.get("role"))) {
      String reason=required(input == null ? Map.of() : input,"reason",200);
      if ("Removed".equals(listing.get("status"))) throw bad("This listing has already been removed.");
      Integer active=db.queryForObject("SELECT COUNT(*) FROM purchase_requests WHERE listing_id=? AND status IN ('Pending','Approved')",Integer.class,id);
      if (active != null && active > 0) throw bad("Stop active transactions with a reason before removing this listing.");
      recordListingModeration(listing,user,"Removed",reason);
    } else {
      Integer approved=db.queryForObject("SELECT COUNT(*) FROM purchase_requests WHERE listing_id=? AND status='Approved'",Integer.class,id);
      if (approved != null && approved > 0) throw bad("This item has an approved transaction and cannot be removed while the transaction is in progress.");
      var pending=db.queryForList("SELECT id,buyer FROM purchase_requests WHERE listing_id=? AND status='Pending' FOR UPDATE",id);
      for (var request : pending) notifyUser(id(request,"buyer"),id(request,"id"),"The seller removed the listing. Your purchase request was rejected.");
    }
    db.update("UPDATE listings SET status='Removed',removed_by=? WHERE id=?", "ADMIN".equals(user.get("role")) ? "Admin" : "Owner", id);
    db.update("UPDATE purchase_requests SET status='Rejected',rejected_at=NOW() WHERE listing_id=? AND status='Pending'", id);
    return Map.of("ok", true);
  }

  @PostMapping("/admin/listings/{id}/restore")
  @Transactional
  public Map<String, Object> restoreListing(@RequestHeader("Authorization") String auth, @PathVariable long id, @RequestBody Map<String,Object> input) {
    var administrator=account(auth);
    requireAdmin(administrator);
    String reason=required(input,"reason",200);
    var listing = listingForUpdate(id);
    if (!"Removed".equals(listing.get("status"))) throw bad("Only removed listings can be restored.");
    if (!"Admin".equals(listing.get("removed_by"))) throw bad("Only listings removed by an administrator can be restored by an administrator.");
    Integer active = db.queryForObject("""
        SELECT COUNT(*) FROM purchase_requests WHERE listing_id=? AND status IN ('Approved','Completed')
        """, Integer.class, id);
    if (active != null && active > 0) throw bad("This item has an approved or completed transaction and cannot be made available.");
    var sellers = db.queryForList("SELECT id FROM accounts WHERE id=? AND verified=TRUE AND suspended=FALSE AND deleted=FALSE", id(listing,"seller"));
    if (sellers.isEmpty()) throw bad("The seller must have an active verified account.");
    db.update("UPDATE listings SET status='Available',removed_by=NULL WHERE id=?", id);
    recordListingModeration(listing,administrator,"Restored",reason);
    return Map.of("ok",true);
  }

  private void recordListingModeration(Map<String,Object> listing, Map<String,Object> administrator, String action, String reason) {
    db.update("INSERT INTO listing_moderation_actions(listing_id,listing_title,administrator_id,action,reason) VALUES(?,?,?,?,?)",id(listing,"id"),listing.get("title"),id(administrator,"id"),action,reason);
    Long actionId=db.queryForObject("SELECT LAST_INSERT_ID()",Long.class);
    String verb=action.equals("Removed") ? "removed" : "restored";
    db.update("INSERT INTO notifications(recipient,listing_action_id,message) VALUES(?,?,?)",id(listing,"seller"),actionId,"An administrator "+verb+" your listing. Reason: "+reason);
  }

  @PostMapping("/listings/{id}/report")
  @Transactional
  public Map<String, Object> report(@RequestHeader("Authorization") String auth, @PathVariable long id, @RequestBody Map<String,Object> input) {
    var actor=account(auth); requireStudent(actor);
    String reason=required(input,"reason",200);
    var listing=listingForUpdate(id);
    if (!"Available".equals(listing.get("status"))) throw bad("This listing is unavailable.");
    if (id(actor,"id")==id(listing,"seller")) throw bad("You cannot report your own listing.");
    if (!db.queryForList("SELECT id FROM listing_reports WHERE listing_id=? AND reporter_id=? AND status='Pending'",id,id(actor,"id")).isEmpty()) throw bad("You already have a pending report for this listing.");
    db.update("INSERT INTO listing_reports(listing_id,listing_title,reporter_id,reason) VALUES(?,?,?,?)",id,listing.get("title"),id(actor,"id"),reason);
    db.update("UPDATE listings SET reported=TRUE WHERE id=?",id);
    return Map.of("ok", true);
  }

  @GetMapping("/admin/listings/{id}/reports")
  public List<Map<String,Object>> listingReports(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    requireAdmin(account(auth));
    return db.queryForList("""
        SELECT r.*, reporter.name AS reporter_name, reviewer.name AS reviewer_name
        FROM listing_reports r LEFT JOIN accounts reporter ON reporter.id=r.reporter_id
        LEFT JOIN accounts reviewer ON reviewer.id=r.reviewer_id WHERE r.listing_id=? ORDER BY r.id DESC
        """,id);
  }

  @PostMapping("/admin/reports/{reportId}")
  @Transactional
  public Map<String,Object> reviewReport(@RequestHeader("Authorization") String auth, @PathVariable long reportId, @RequestBody Map<String,Object> input) {
    var admin=account(auth); requireAdmin(admin);
    String status=choice(input,"status",Set.of("Resolved","Dismissed"));
    Object raw=input.get("note");
    if (raw!=null && (!(raw instanceof String) || ((String)raw).length()>200)) throw bad("Enter a valid review note.");
    String note=raw==null ? "" : ((String)raw).trim();
    var found=db.queryForList("SELECT listing_id FROM listing_reports WHERE id=?",reportId);
    if (found.isEmpty()) throw bad("Report not found.");
    long listingId=id(found.getFirst(),"listing_id");
    var listing=listingForUpdate(listingId);
    var rows=db.queryForList("SELECT * FROM listing_reports WHERE id=? FOR UPDATE",reportId);
    var report=rows.getFirst();
    if (!"Pending".equals(report.get("status"))) throw bad("This report was already reviewed.");
    db.update("UPDATE listing_reports SET status=?,review_note=?,reviewer_id=?,reviewed_at=NOW() WHERE id=?",status,note,id(admin,"id"),reportId);
    db.update("UPDATE listings SET reported=EXISTS(SELECT 1 FROM listing_reports r WHERE r.listing_id=? AND r.status='Pending') WHERE id=?",listingId,listingId);
    if (report.get("reporter_id")!=null) db.update("INSERT INTO notifications(recipient,report_id,message) VALUES(?,?,?)",id(report,"reporter_id"),reportId,"Your report for “"+listing.get("title")+"” was "+status.toLowerCase(Locale.ROOT)+".");
    return Map.of("ok",true);
  }

  @PostMapping("/suggestions")
  public Map<String, Object> suggest(@RequestHeader("Authorization") String auth, @RequestBody Map<String, Object> input) {
    account(auth);
    var selectedCategory = categoryChoice(input, false);
    String categoryName = (String) selectedCategory.get("name");
    int category = ((Number) selectedCategory.get("suggest_percent")).intValue();
    String conditionName = choice(input, "condition", CONDITIONS);
    String rateName = switch (conditionName) { case "Good" -> "Used: Good"; case "Fair" -> "Used: Fair"; default -> conditionName; };
    var rates=db.queryForList("SELECT suggest_percent FROM condition_rates WHERE name=?",rateName);
    if (rates.isEmpty()) throw bad("Condition rate is unavailable. Please try again later.");
    int condition=((Number)rates.getFirst().get("suggest_percent")).intValue();
    BigDecimal price = money(input,"original").multiply(BigDecimal.valueOf(category * condition, 4));
    String title = required(input, "title", 120);
    var prices = db.queryForList("""
        SELECT price FROM purchase_requests
        WHERE status='Completed' AND completed_at >= NOW() - INTERVAL 90 DAY
          AND LOWER(TRIM(completed_title))=LOWER(TRIM(?))
          AND completed_category=? AND (completed_condition=? OR
            (?='Used: Good' AND completed_condition='Good') OR
            (?='Used: Fair' AND completed_condition='Fair'))
        ORDER BY price
        """, BigDecimal.class, title, categoryName, conditionName, conditionName, conditionName);
    Map<String, Object> result = new HashMap<>();
    result.put("price", price.setScale(2,RoundingMode.HALF_UP));
    result.put("count", prices.size());
    if (!prices.isEmpty()) {
      int middle = prices.size() / 2;
      BigDecimal median = prices.size() % 2 == 1 ? prices.get(middle)
          : prices.get(middle - 1).add(prices.get(middle)).divide(BigDecimal.valueOf(2), 2, RoundingMode.HALF_UP);
      result.put("median", median);
    }
    return result;
  }

  @PostMapping("/requests")
  @Transactional
  public Map<String, Object> request(@RequestHeader("Authorization") String auth, @RequestBody Map<String, Object> input) {
    var actor=account(auth);
    requireStudent(actor);
    long buyer = id(actor,"id");
    long listingId = id(input,"listing");
    var listing = listingForUpdate(listingId);
    if (buyer == id(listing,"seller") || !"Available".equals(listing.get("status"))) throw bad("This listing is unavailable for purchase.");
    var sellers = db.queryForList("SELECT id FROM accounts WHERE id=? AND suspended=FALSE AND deleted=FALSE FOR UPDATE", id(listing,"seller"));
    if (sellers.isEmpty()) throw bad("This listing is unavailable for purchase.");
    if (db.queryForObject("SELECT COUNT(*) FROM purchase_requests WHERE listing_id=? AND buyer=? AND status='Pending'", Integer.class, listingId,buyer) > 0) {
      throw bad("You already have a pending request for this item.");
    }
    if (money(input,"price").compareTo((BigDecimal) listing.get("price")) != 0 ||
        !required(input,"meetup",120).equals(listing.get("meetup"))) throw bad("The listing changed. Reopen it to review the current details.");
    var meetupAt = parseMeetup(input);
    db.update("INSERT INTO purchase_requests(listing_id,buyer,price,meetup,payment,meetup_at,meetup_proposed_by,request_title,request_category,request_condition,request_description,request_image) VALUES(?,?,?,?,?,?,?,?,?,?,?,?)",
        listingId, buyer, listing.get("price"), listing.get("meetup"), choice(input,"payment",Set.of("Cash on Meetup","TNG eWallet Transfer")), meetupAt, buyer, listing.get("title"),listing.get("category"),listing.get("condition_name"),listing.get("description"),listing.get("image"));
    Long requestId = db.queryForObject("SELECT id FROM purchase_requests WHERE listing_id=? AND buyer=? AND status='Pending' ORDER BY id DESC LIMIT 1", Long.class, listingId, buyer);
    notifyUser(id(listing,"seller"), requestId, "New purchase request for " + listing.get("title") + ".");
    return Map.of("ok", true);
  }

  @GetMapping("/requests")
  public List<Map<String, Object>> requests(@RequestHeader("Authorization") String auth,
      @RequestParam(defaultValue="false") boolean admin) {
    var user = account(auth);
    if (admin) {
      requireAdmin(user);
      return db.queryForList(REQUESTS + " ORDER BY r.id DESC");
    }
    return db.queryForList(REQUESTS + " WHERE r.buyer=? OR l.seller=? ORDER BY r.id DESC", id(user,"id"),id(user,"id"));
  }

  @PostMapping("/requests/{id}")
  @Transactional
  public Map<String, Object> updateRequest(@RequestHeader("Authorization") String auth, @PathVariable long id,
      @RequestBody Map<String, Object> input) {
    var actor = account(auth);
    requireStudent(actor);
    long seller = id(actor,"id");
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?", id);
    if (rows.isEmpty()) throw bad("Request not found.");
    long listingId = id(rows.getFirst(),"listing_id");
    var listing = listingForUpdate(listingId);
    if (seller != id(listing,"seller")) throw forbidden("Only the seller can update this request.");
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE", id);
    String next = choice(input,"status",Set.of("Approved","Rejected","Completed"));
    String current = (String) request.get("status");
    if (next.equals("Completed") ? !current.equals("Approved") : !current.equals("Pending")) throw bad("This request has already changed.");
    if (next.equals("Approved")) {
      if (request.get("meetup_proposed_by") != null && id(request,"meetup_proposed_by") == seller) throw bad("The buyer must confirm your proposed time.");
      if (request.get("meetup_at") != null && meetupTime(request.get("meetup_at")).isBefore(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC))) throw bad("The meetup time has passed. Propose another time.");
      approveRequest(listing, listingId, id);
    }
    if (next.equals("Completed")) {
      db.update("UPDATE listings SET status='Sold' WHERE id=? AND status='Reserved'", listingId);
      db.update("""
          UPDATE purchase_requests SET completed_at=NOW(), completed_title=?,
            completed_category=?, completed_condition=? WHERE id=?
          """, Objects.toString(request.get("request_title"),Objects.toString(listing.get("title"))), Objects.toString(request.get("request_category"),Objects.toString(listing.get("category"))), Objects.toString(request.get("request_condition"),Objects.toString(listing.get("condition_name"))), id);
    }
    db.update("UPDATE purchase_requests SET status=?,approved_at=IF(?='Approved',NOW(),approved_at),rejected_at=IF(?='Rejected',NOW(),rejected_at) WHERE id=?", next,next,next,id);
    notifyUser(id(request,"buyer"), id, "Your request for " + listing.get("title") + " was " + next.toLowerCase(Locale.ROOT) + ".");
    return Map.of("ok", true);
  }

  @PostMapping("/requests/{id}/cancel")
  @Transactional
  public Map<String, Object> cancelOwnRequest(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    var buyer = account(auth);
    requireStudent(buyer);
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?", id);
    if (rows.isEmpty()) throw bad("Request not found.");
    var listing = listingForUpdate(id(rows.getFirst(), "listing_id"));
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE", id);
    if (id(buyer, "id") != id(request, "buyer")) throw forbidden("Only the buyer can cancel this request.");
    if (!"Pending".equals(request.get("status"))) throw bad("Only pending requests can be cancelled.");
    db.update("UPDATE purchase_requests SET status='Cancelled',stopped_at=NOW() WHERE id=?", id);
    notifyUser(id(listing, "seller"), id, "The buyer cancelled their request for " + Objects.toString(request.get("request_title"), Objects.toString(listing.get("title"))) + ".");
    return Map.of("ok", true);
  }

  @PostMapping("/requests/{id}/propose-time")
  @Transactional
  public Map<String, Object> proposeTime(@RequestHeader("Authorization") String auth, @PathVariable long id,
      @RequestBody Map<String, Object> input) {
    var actor=account(auth);
    requireStudent(actor);
    long seller = id(actor,"id");
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?", id);
    if (rows.isEmpty()) throw bad("Request not found.");
    long listingId = id(rows.getFirst(),"listing_id");
    var listing = listingForUpdate(listingId);
    if (id(listing,"seller") != seller) throw forbidden("Only the seller can propose another time.");
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE",id);
    if (!"Pending".equals(request.get("status")) || !"Available".equals(listing.get("status"))) throw bad("This request is no longer pending.");
    db.update("UPDATE purchase_requests SET meetup_at=?,meetup_proposed_by=? WHERE id=?", parseMeetup(input),seller,id);
    notifyUser(id(request,"buyer"),id,"The seller proposed another meetup time for " + listing.get("title") + ".");
    return Map.of("ok",true);
  }

  @PostMapping("/requests/{id}/accept-time")
  @Transactional
  public Map<String, Object> acceptTime(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    var actor=account(auth);
    requireStudent(actor);
    long buyer = id(actor,"id");
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?",id);
    if (rows.isEmpty()) throw bad("Request not found.");
    long listingId = id(rows.getFirst(),"listing_id");
    var listing = listingForUpdate(listingId);
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE",id);
    if (id(request,"buyer") != buyer) throw forbidden("Only the buyer can accept this proposal.");
    if (!"Pending".equals(request.get("status")) || request.get("meetup_proposed_by")==null ||
        id(request,"meetup_proposed_by") != id(listing,"seller")) throw bad("There is no seller proposal to accept.");
    if (request.get("meetup_at")==null || meetupTime(request.get("meetup_at")).isBefore(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC))) throw bad("The proposed meetup time has passed.");
    approveRequest(listing,listingId,id);
    db.update("UPDATE purchase_requests SET status='Approved',approved_at=NOW() WHERE id=?",id);
    notifyUser(id(listing,"seller"),id,"The buyer accepted your meetup time for " + listing.get("title") + ".");
    return Map.of("ok",true);
  }

  @PostMapping("/requests/{id}/decline-time")
  @Transactional
  public Map<String, Object> declineTime(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    var actor=account(auth);
    requireStudent(actor);
    long buyer = id(actor,"id");
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?",id);
    if (rows.isEmpty()) throw bad("Request not found.");
    var listing = listingForUpdate(id(rows.getFirst(),"listing_id"));
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE",id);
    if (id(request,"buyer") != buyer) throw forbidden("Only the buyer can decline this proposal.");
    if (!"Pending".equals(request.get("status")) || request.get("meetup_proposed_by")==null ||
        id(request,"meetup_proposed_by") != id(listing,"seller")) throw bad("There is no seller proposal to decline.");
    db.update("UPDATE purchase_requests SET status='Rejected',rejected_at=NOW() WHERE id=?",id);
    notifyUser(id(listing,"seller"),id,"The buyer declined the proposed meetup time for " + listing.get("title") + ".");
    return Map.of("ok",true);
  }

  private void approveRequest(Map<String,Object> listing, long listingId, long requestId) {
    if (!"Available".equals(listing.get("status"))) throw bad("This listing is no longer available.");
    var others = db.queryForList("SELECT id,buyer FROM purchase_requests WHERE listing_id=? AND id<>? AND status='Pending' FOR UPDATE",listingId,requestId);
    db.update("UPDATE listings SET status='Reserved' WHERE id=?",listingId);
    db.update("UPDATE purchase_requests SET status='Rejected',rejected_at=NOW() WHERE listing_id=? AND id<>? AND status='Pending'",listingId,requestId);
    for (var other : others) notifyUser(id(other,"buyer"),id(other,"id"),"Another request was accepted for " + listing.get("title") + ".");
  }

  private java.time.LocalDateTime meetupTime(Object value) {
    if (value instanceof java.time.LocalDateTime local) return local;
    if (value instanceof java.sql.Timestamp timestamp) return timestamp.toLocalDateTime();
    throw bad("Invalid meetup time.");
  }

  private java.time.LocalDateTime parseMeetup(Map<String,Object> input) {
    try {
      var instant = java.time.Instant.parse(required(input,"meetupAt",40));
      if (!instant.isAfter(java.time.Instant.now())) throw bad("Choose a future meetup time.");
      return java.time.LocalDateTime.ofInstant(instant,java.time.ZoneOffset.UTC);
    } catch (java.time.format.DateTimeParseException ex) { throw bad("Choose a valid meetup time."); }
  }

  private void notifyUser(long recipient, Long requestId, String message) {
    db.update("INSERT INTO notifications(recipient,request_id,message) VALUES(?,?,?)",recipient,requestId,message);
  }

  @GetMapping("/notifications")
  public List<Map<String,Object>> notifications(@RequestHeader("Authorization") String auth) {
    return db.queryForList("""
      SELECT n.id,n.request_id,n.listing_action_id,n.exchange_action_id,n.report_id,n.message,n.is_read,n.created_at,
        a.listing_id,a.listing_title,a.action AS listing_action,a.reason AS listing_reason,admin.name AS moderator_name,
        ea.exchange_item_id,ea.action AS exchange_action,ea.reason AS exchange_reason,
        ei.title AS exchange_title,exadmin.name AS exchange_moderator_name,
        rp.listing_title AS report_title,rp.reason AS report_reason,rp.status AS report_status,rp.review_note AS report_review_note
      FROM notifications n LEFT JOIN listing_moderation_actions a ON a.id=n.listing_action_id
      LEFT JOIN accounts admin ON admin.id=a.administrator_id
      LEFT JOIN exchange_moderation_actions ea ON ea.id=n.exchange_action_id
      LEFT JOIN exchange_items ei ON ei.id=ea.exchange_item_id LEFT JOIN accounts exadmin ON exadmin.id=ea.administrator_id
      LEFT JOIN listing_reports rp ON rp.id=n.report_id
      WHERE n.recipient=? ORDER BY n.id DESC LIMIT 100
      """,id(account(auth),"id"));
  }

  @PostMapping("/notifications/{id}/read")
  public Map<String,Object> readNotification(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    if (db.update("UPDATE notifications SET is_read=TRUE WHERE id=? AND recipient=?",id,id(account(auth),"id")) == 0) throw bad("Notification not found.");
    return Map.of("ok",true);
  }

  @GetMapping("/notifications/{id}/exchange")
  public Map<String,Object> exchangeNotification(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    long user=id(account(auth),"id");
    var rows=db.queryForList("""
        SELECT e.id,e.title,e.image,a.action,a.reason,a.created_at,admin.name AS administrator_name
        FROM notifications n JOIN exchange_moderation_actions a ON a.id=n.exchange_action_id
        JOIN exchange_items e ON e.id=a.exchange_item_id LEFT JOIN accounts admin ON admin.id=a.administrator_id
        WHERE n.id=? AND n.recipient=?
        """,id,user);
    if (rows.isEmpty()) throw bad("Exchange notification not found.");
    return rows.getFirst();
  }

  @PostMapping("/admin/requests/{id}/cancel")
  @Transactional
  public Map<String,Object> adminCancelRequest(@RequestHeader("Authorization") String auth, @PathVariable long id, @RequestBody Map<String,Object> input) {
    var administrator=account(auth);
    requireAdmin(administrator);
    String reason=required(input,"reason",200);
    var rows = db.queryForList("SELECT listing_id FROM purchase_requests WHERE id=?",id);
    if (rows.isEmpty()) throw bad("Transaction not found.");
    long listingId = id(rows.getFirst(),"listing_id");
    var listing = listingForUpdate(listingId);
    var request = db.queryForMap("SELECT * FROM purchase_requests WHERE id=? FOR UPDATE",id);
    String status = Objects.toString(request.get("status"));
    if (!status.equals("Pending") && !status.equals("Approved")) throw bad("Only pending or approved transactions can be stopped.");
    if (input.containsKey("relist") && !(input.get("relist") instanceof Boolean)) throw bad("Select a valid listing action.");
    boolean relist=Boolean.TRUE.equals(input.get("relist"));
    if (status.equals("Approved") && "Reserved".equals(listing.get("status"))) {
      if (relist) db.update("UPDATE listings SET status='Available' WHERE id=?",listingId);
      else {
        db.update("UPDATE listings SET status='Removed',removed_by='Admin' WHERE id=?",listingId);
        recordListingModeration(listing,administrator,"Removed",reason);
      }
    }
    db.update("UPDATE purchase_requests SET status='Cancelled',stop_reason=?,stopped_by=?,stopped_at=NOW() WHERE id=?",reason,id(administrator,"id"),id);
    String message = "An administrator stopped the transaction. Reason: " + reason;
    notifyUser(id(request,"buyer"),id,message);
    notifyUser(id(listing,"seller"),id,message);
    return Map.of("ok",true);
  }

  @GetMapping("/reuse-statistics")
  public Map<String, Object> reuseStatistics(@RequestHeader("Authorization") String auth) {
    var actor = account(auth);
    var counts = db.queryForMap("""
        SELECT (SELECT COUNT(*) FROM purchase_requests r
                JOIN listings l ON l.id=r.listing_id
                JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
                WHERE r.status='Completed') AS purchases,
               (SELECT COUNT(*) FROM purchase_requests WHERE status='Completed') AS all_purchases,
               (SELECT COUNT(*) FROM exchange_matches WHERE status='Finished') AS exchanges
        """);
    long purchases = ((Number) counts.get("purchases")).longValue();
    long exchanges = ((Number) counts.get("exchanges")).longValue();
    var monthly = db.queryForList("""
        SELECT month_key, SUM(purchases) AS purchases, SUM(exchanged_items) AS exchanged_items
        FROM (
          SELECT DATE_FORMAT(r.completed_at, '%Y-%m') AS month_key, COUNT(*) AS purchases, 0 AS exchanged_items
          FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
          JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
          WHERE r.status='Completed' AND r.completed_at IS NOT NULL
          GROUP BY DATE_FORMAT(r.completed_at, '%Y-%m')
          UNION ALL
          SELECT DATE_FORMAT(GREATEST(finished_one_at, finished_two_at), '%Y-%m') AS month_key,
                 0 AS purchases, COUNT(*) * 2 AS exchanged_items
          FROM exchange_matches WHERE status='Finished' AND finished_one_at IS NOT NULL AND finished_two_at IS NOT NULL
          GROUP BY DATE_FORMAT(GREATEST(finished_one_at, finished_two_at), '%Y-%m')
        ) activity GROUP BY month_key ORDER BY month_key
        """);
    var categories = db.queryForList("""
        SELECT COALESCE(NULLIF(r.completed_category,''), NULLIF(r.request_category,''), NULLIF(l.category,''), 'Uncategorized') AS category,
               COUNT(*) AS item_count
        FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
        JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
        WHERE r.status='Completed'
        GROUP BY COALESCE(NULLIF(r.completed_category,''), NULLIF(r.request_category,''), NULLIF(l.category,''), 'Uncategorized')
        ORDER BY item_count DESC, category ASC
        """);
    var result = new LinkedHashMap<String, Object>();
    result.put("completedTransactions", purchases);
    result.put("exchangedItems", exchanges * 2);
    result.put("totalItems", purchases + exchanges * 2);
    result.put("incompleteTransactions", ((Number) counts.get("all_purchases")).longValue() - purchases);
    result.put("monthly", monthly);
    result.put("categories", categories);
    if ("STUDENT".equals(actor.get("role"))) {
      long user = id(actor, "id");
      var personal = db.queryForMap("""
          SELECT (SELECT COUNT(*) FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
                  JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
                  WHERE r.status='Completed' AND r.buyer=?) AS bought,
                 (SELECT COUNT(*) FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
                  JOIN accounts b ON b.id=r.buyer JOIN accounts s ON s.id=l.seller
                  WHERE r.status='Completed' AND l.seller=?) AS sold,
                 (SELECT COUNT(*) FROM exchange_matches WHERE status='Finished' AND (user_one=? OR user_two=?)) AS exchanged
          """, user, user, user, user);
      result.put("personal", personal);
    }
    return result;
  }

  @GetMapping("/exchange")
  public Map<String, Object> exchange(@RequestHeader("Authorization") String auth) {
    long user = id(account(auth),"id");
    return Map.of("contributions", db.queryForList("""
        SELECT e.id,e.title,e.description,e.image,e.recipient,e.waiting,e.cancelled,
          EXISTS(SELECT 1 FROM exchange_items m WHERE m.contribution=e.id) AS has_exchanged
        FROM exchange_items e WHERE e.owner=? AND e.removed=FALSE ORDER BY e.id DESC
        """,user),
        "matches", db.queryForList("""
          SELECT e.id,e.title,e.description,e.image,e.contribution,e.owner,e.cancelled,
            p.id AS match_id,p.status AS match_status,
            CASE WHEN p.user_one=? THEN p.decision_one ELSE p.decision_two END AS my_decision,
            CASE WHEN p.user_one=? THEN p.finished_one_at IS NOT NULL ELSE p.finished_two_at IS NOT NULL END AS my_finished
          FROM exchange_items e LEFT JOIN exchange_matches p ON p.status IN ('Pending','Confirmed','Finished')
            AND ((p.item_one=e.id AND p.item_two=e.contribution) OR (p.item_two=e.id AND p.item_one=e.contribution))
          WHERE e.recipient=? ORDER BY e.id DESC
          """,user,user,user));
  }

  @PostMapping("/exchange")
  public Map<String, Object> contribute(@RequestHeader("Authorization") String auth, @RequestBody Map<String, Object> input) {
    long user = id(account(auth),"id");
    String image = required(input,"image",2_800_000);
    if (!image.matches("data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+")) throw bad("Choose a JPEG, PNG or WebP image smaller than 2 MB.");
    Object rawDescription = input.get("description");
    if (rawDescription != null && !(rawDescription instanceof String)) throw bad("Enter a valid description.");
    String description = rawDescription == null ? "" : ((String) rawDescription).trim();
    if (description.length() > 2000) throw bad("Description must be at most 2000 characters.");
    db.update("INSERT INTO exchange_items(owner,title,category,condition_name,description,image) VALUES(?,?,?,?,?,?)",
        user, required(input,"title",120), "Unspecified", "Unspecified", description, image);
    return Map.of("ok",true);
  }

  @DeleteMapping("/exchange/{itemId}")
  @Transactional
  public Map<String,Object> withdrawExchange(@RequestHeader("Authorization") String auth, @PathVariable long itemId) {
    long user = id(account(auth),"id");
    // Use the same lock order as matching so a withdrawal cannot race with a match.
    db.queryForList("SELECT id FROM exchange_items ORDER BY id FOR UPDATE");
    var rows = db.queryForList("SELECT * FROM exchange_items WHERE id=? AND owner=? AND removed=FALSE",itemId,user);
    if (rows.isEmpty()) throw bad("Exchange item not found.");
    var item = rows.getFirst();
    if (item.get("recipient") != null || !db.queryForList("SELECT id FROM exchange_items WHERE contribution=?",itemId).isEmpty()) {
      throw bad("This item has already been matched and cannot be removed.");
    }
    db.update("UPDATE exchange_items SET removed=TRUE,removed_by='Owner',waiting=FALSE WHERE id=?",itemId);
    return Map.of("ok",true);
  }

  @PostMapping("/exchange/match")
  @Transactional
  public Map<String,Object> match(@RequestHeader("Authorization") String auth, @RequestBody Map<String,Object> input) {
    long user = id(account(auth),"id"), contribution = id(input,"contribution");
    db.queryForList("SELECT id FROM exchange_items ORDER BY id FOR UPDATE");
    var items = db.queryForList("SELECT * FROM exchange_items WHERE id=? AND owner=?",contribution,user);
    if (items.isEmpty()) throw bad("Choose one of your own contributions.");
    var own = items.getFirst();
    if (exchangeRemoved(own.get("removed")) || own.get("recipient") != null || own.get("image")==null) throw bad("This item is not available for exchange.");
    if (!db.queryForList("SELECT id FROM exchange_items WHERE contribution=?",contribution).isEmpty()) throw bad("This contribution has already been exchanged.");
    db.update("UPDATE exchange_items SET waiting=TRUE WHERE id=?",contribution);
    var candidates = db.queryForList("""
      SELECT e.* FROM exchange_items e JOIN accounts a ON a.id=e.owner
      WHERE e.owner<>? AND e.waiting=TRUE AND e.removed=FALSE AND e.recipient IS NULL
      AND e.image IS NOT NULL AND e.image<>'' AND a.verified=TRUE AND a.suspended=FALSE AND a.deleted=FALSE
      AND NOT EXISTS (SELECT 1 FROM exchange_items used WHERE used.contribution=e.id)
      ORDER BY e.id
      """,user);
    if (candidates.isEmpty()) return Map.of("waiting",true);
    var other = candidates.get(RANDOM.nextInt(candidates.size()));
    long otherId=id(other,"id"), otherOwner=id(other,"owner");
    db.update("UPDATE exchange_items SET recipient=?,contribution=?,waiting=FALSE WHERE id=?",otherOwner,otherId,contribution);
    db.update("UPDATE exchange_items SET recipient=?,contribution=?,waiting=FALSE WHERE id=?",user,contribution,otherId);
    db.update("INSERT INTO exchange_matches(item_one,item_two,user_one,user_two) VALUES(?,?,?,?)",contribution,otherId,user,otherOwner);
    long matchId = db.queryForObject("SELECT LAST_INSERT_ID()",Long.class);
    notifyUser(otherOwner,null,"Your Blind Donut Exchange match is ready for your confirmation!");
    Map<String,Object> result = new HashMap<>();
    result.put("id",otherId); result.put("title",other.get("title"));
    result.put("description",Objects.toString(other.get("description"),"")); result.put("image",other.get("image"));
    result.put("waiting",false); result.put("match_id",matchId);
    return result;
  }

  @PostMapping("/exchange/matches/{matchId}/decision")
  @Transactional
  public Map<String,Object> decideExchange(@RequestHeader("Authorization") String auth, @PathVariable long matchId, @RequestBody Map<String,Object> input) {
    long user=id(account(auth),"id");
    String decision=choice(input,"decision",Set.of("Accept","Reject"));
    db.queryForList("SELECT id FROM exchange_items ORDER BY id FOR UPDATE");
    var rows=db.queryForList("SELECT * FROM exchange_matches WHERE id=? AND (user_one=? OR user_two=?) FOR UPDATE",matchId,user,user);
    if(rows.isEmpty()) throw forbidden("Exchange match not found.");
    var match=rows.getFirst();
    if (!"Pending".equals(match.get("status"))) throw bad("This exchange has already changed. Please refresh.");
    long u1=id(match,"user_one"), u2=id(match,"user_two"), i1=id(match,"item_one"), i2=id(match,"item_two");
    String column=user==u1?"decision_one":"decision_two";
    if (!"Pending".equals(match.get(column))) throw bad("You have already responded to this exchange.");
    if (decision.equals("Reject")) {
      db.update("UPDATE exchange_matches SET status='Rejected',"+column+"='Rejected' WHERE id=?",matchId);
      db.update("UPDATE exchange_items SET recipient=NULL,contribution=NULL,waiting=FALSE WHERE id IN (?,?)",i1,i2);
      notifyUser(user==u1?u2:u1,null,"Your Blind Donut Exchange match was declined. You can choose to join the queue again.");
      notifyUser(user,null,"You declined the Blind Donut Exchange. You can choose to join the queue again.");
      return Map.of("status","Rejected");
    }
    db.update("UPDATE exchange_matches SET "+column+"='Accepted' WHERE id=?",matchId);
    String other=Objects.toString(match.get(user==u1?"decision_two":"decision_one"));
    if (other.equals("Accepted")) {
      db.update("UPDATE exchange_matches SET status='Confirmed' WHERE id=?",matchId);
      notifyUser(u1,null,"Both students accepted your Blind Donut Exchange. You can now message each other.");
      notifyUser(u2,null,"Both students accepted your Blind Donut Exchange. You can now message each other.");
      return Map.of("status","Confirmed");
    }
    notifyUser(user==u1?u2:u1,null,"The other student accepted your Blind Donut Exchange. Please respond.");
    return Map.of("status","Pending");
  }

  @PostMapping("/exchange/matches/{matchId}/finish")
  @Transactional
  public Map<String,Object> finishExchange(@RequestHeader("Authorization") String auth, @PathVariable long matchId) {
    long user=id(account(auth),"id");
    db.queryForList("SELECT id FROM exchange_items ORDER BY id FOR UPDATE");
    var rows=db.queryForList("SELECT * FROM exchange_matches WHERE id=? AND (user_one=? OR user_two=?) FOR UPDATE",matchId,user,user);
    if (rows.isEmpty()) throw forbidden("Exchange match not found.");
    var match=rows.getFirst();
    if (!"Confirmed".equals(match.get("status"))) throw bad("Only confirmed exchanges can be marked as finished.");
    long one=id(match,"user_one"), two=id(match,"user_two");
    String own=user==one ? "finished_one_at" : "finished_two_at";
    String other=user==one ? "finished_two_at" : "finished_one_at";
    if (match.get(own)!=null) throw bad("You have already marked this exchange as finished.");
    db.update("UPDATE exchange_matches SET "+own+"=NOW() WHERE id=?",matchId);
    if (match.get(other)!=null) {
      db.update("UPDATE exchange_matches SET status='Finished' WHERE id=?",matchId);
      notifyUser(one,null,"Both students marked the Blind Donut Exchange as finished.");
      notifyUser(two,null,"Both students marked the Blind Donut Exchange as finished.");
      return Map.of("status","Finished");
    }
    notifyUser(user==one?two:one,null,"The other student marked the Blind Donut Exchange as finished. Please mark it finished when you are ready.");
    return Map.of("status","Confirmed","my_finished",true);
  }

  @PostMapping("/chats/listing/{listingId}")
  @Transactional
  public Map<String,Object> chatListing(@RequestHeader("Authorization") String auth, @PathVariable long listingId) {
    long user=id(account(auth),"id");
    var rows=db.queryForList("SELECT l.seller,l.title FROM listings l JOIN accounts a ON a.id=l.seller WHERE l.id=? AND l.status<>'Removed' AND a.deleted=FALSE AND a.suspended=FALSE",listingId);
    if(rows.isEmpty()) throw bad("Listing is no longer available.");
    long seller=id(rows.getFirst(),"seller"); if (seller==user) throw bad("You cannot message yourself.");
    return openChat(user,seller,"LISTING",listingId,Objects.toString(rows.getFirst().get("title")));
  }

  @PostMapping("/chats/request/{requestId}")
  @Transactional
  public Map<String,Object> chatRequest(@RequestHeader("Authorization") String auth, @PathVariable long requestId) {
    long user=id(account(auth),"id");
    var rows=db.queryForList("""
        SELECT r.buyer,l.seller,l.id AS listing_id,l.title
        FROM purchase_requests r JOIN listings l ON l.id=r.listing_id
        WHERE r.id=? AND (r.buyer=? OR l.seller=?)
        """,requestId,user,user);
    if(rows.isEmpty()) throw forbidden("Transaction not found.");
    var request=rows.getFirst();
    long buyer=id(request,"buyer"),seller=id(request,"seller");
    long other=user==buyer?seller:buyer;
    if (db.queryForList("SELECT id FROM accounts WHERE id=? AND deleted=FALSE AND suspended=FALSE",other).isEmpty())
      throw bad("This user is unavailable.");
    return openChat(user,other,"LISTING",id(request,"listing_id"),Objects.toString(request.get("title")));
  }

  @PostMapping("/chats/exchange/{itemId}")
  @Transactional
  public Map<String,Object> chatExchange(@RequestHeader("Authorization") String auth, @PathVariable long itemId) {
    long user=id(account(auth),"id");
    var rows=db.queryForList("SELECT e.id,e.owner,e.recipient,e.title,e.contribution,e.cancelled FROM exchange_items e JOIN exchange_items reciprocal ON reciprocal.id=e.contribution AND reciprocal.contribution=e.id WHERE e.id=? AND (e.owner=? OR e.recipient=?)",itemId,user,user);
    if(rows.isEmpty()) throw bad("Chat is available after a mutual exchange match.");
    var e=rows.getFirst();
    if (exchangeRemoved(e.get("cancelled"))) throw bad("This exchange was cancelled.");
    Integer pending=db.queryForObject("SELECT COUNT(*) FROM exchange_matches WHERE status='Pending' AND ((item_one=? AND item_two=?) OR (item_one=? AND item_two=?))",Integer.class,itemId,id(e,"contribution"),id(e,"contribution"),itemId);
    if (pending != null && pending > 0) throw bad("Both students must accept the exchange before messaging.");
    long owner=id(e,"owner"), recipient=id(e,"recipient");
    long key=Math.min(itemId,id(e,"contribution"));
    return openChat(user,user==owner?recipient:owner,"EXCHANGE",key,"Blind Donut Exchange");
  }

  private Map<String,Object> openChat(long one,long two,String kind,long context,String title) {
    long low=Math.min(one,two),high=Math.max(one,two);
    db.update("INSERT INTO chats(user_one,user_two,kind,context_id,title) VALUES(?,?,?,?,?) ON DUPLICATE KEY UPDATE id=LAST_INSERT_ID(id)",low,high,kind,context,title);
    return db.queryForMap("SELECT c.id,c.title,a.name AS other_name FROM chats c JOIN accounts a ON a.id=? WHERE c.user_one=? AND c.user_two=? AND c.kind=? AND c.context_id=?",two,low,high,kind,context);
  }
  private Map<String,Object> chatFor(long chatId,long user) {
    var rows=db.queryForList("SELECT * FROM chats WHERE id=? AND (user_one=? OR user_two=?)",chatId,user,user);
    if(rows.isEmpty()) throw forbidden("Conversation not found."); return rows.getFirst();
  }
  @GetMapping("/chats")
  public List<Map<String,Object>> chats(@RequestHeader("Authorization") String auth) {
    long user=id(account(auth),"id");
    return db.queryForList("""
      SELECT c.id,c.title,c.kind, a.name AS other_name, mr.status AS request_status, (mr.sender<>?) AS request_incoming,
        (SELECT m.text FROM chat_messages m WHERE m.chat_id=c.id ORDER BY m.id DESC LIMIT 1) AS last_message,
        (SELECT COUNT(*) FROM chat_messages m WHERE m.chat_id=c.id AND m.sender<>? AND m.is_read=FALSE) AS unread
      FROM chats c JOIN accounts a ON a.id=IF(c.user_one=?,c.user_two,c.user_one)
      LEFT JOIN message_requests mr ON mr.user_one=c.user_one AND mr.user_two=c.user_two
      WHERE (c.user_one=? OR c.user_two=?) AND EXISTS(SELECT 1 FROM chat_messages cm WHERE cm.chat_id=c.id)
      ORDER BY (SELECT MAX(cm.id) FROM chat_messages cm WHERE cm.chat_id=c.id) DESC
      """,user,user,user,user,user);
  }
  private Map<String,Object> messageState(Map<String,Object> chat,long user) {
    long low=id(chat,"user_one"), high=id(chat,"user_two"), peer=user==low?high:low;
    var requests=db.queryForList("SELECT * FROM message_requests WHERE user_one=? AND user_two=?",low,high);
    var friends=db.queryForList("SELECT * FROM friendships WHERE user_one=? AND user_two=?",low,high);
    Map<String,Object> result=new HashMap<>();
    result.put("status",requests.isEmpty()?"New":requests.getFirst().get("status"));
    result.put("incoming",!requests.isEmpty() && id(requests.getFirst(),"sender") != user);
    result.put("friend_status",friends.isEmpty()?"None":friends.getFirst().get("status"));
    result.put("friend_incoming",!friends.isEmpty() && id(friends.getFirst(),"requester") != user);
    result.put("other_user",peer);
    return result;
  }
  @GetMapping("/chats/{chatId}/state")
  public Map<String,Object> getMessageState(@RequestHeader("Authorization") String auth,@PathVariable long chatId) {
    long user=id(account(auth),"id"); return messageState(chatFor(chatId,user),user);
  }
  @GetMapping("/chats/{chatId}/profile")
  public Map<String,Object> chatPeerProfile(@RequestHeader("Authorization") String auth,@PathVariable long chatId) {
    long user=id(account(auth),"id");
    var chat=chatFor(chatId,user);
    var state=messageState(chat,user);
    long peer=id(state,"other_user");
    var rows=db.queryForList("SELECT id,name,profile_image,verified FROM accounts WHERE id=? AND deleted=FALSE AND suspended=FALSE",peer);
    if(rows.isEmpty()) throw bad("This user is unavailable.");
    Map<String,Object> result=new HashMap<>(rows.getFirst());
    result.put("friend_status",state.get("friend_status"));
    result.put("friend_incoming",state.get("friend_incoming"));
    result.put("message_status",state.get("status"));
    return result;
  }

  @PostMapping("/chats/{chatId}/friend-request")
  @Transactional
  public Map<String,Object> sendFriendRequest(@RequestHeader("Authorization") String auth,@PathVariable long chatId) {
    long user=id(account(auth),"id");
    var chat=chatFor(chatId,user);
    long low=id(chat,"user_one"),high=id(chat,"user_two"),peer=user==low?high:low;
    var accounts=db.queryForList("SELECT id FROM accounts WHERE id IN (?,?) AND deleted=FALSE AND suspended=FALSE ORDER BY id FOR UPDATE",low,high);
    if(accounts.size()!=2) throw bad("This user is unavailable.");
    var messages=db.queryForList("SELECT status FROM message_requests WHERE user_one=? AND user_two=? FOR UPDATE",low,high);
    if(messages.isEmpty() || !"Accepted".equals(messages.getFirst().get("status"))) throw bad("Accept the message request before sending a friend request.");
    var friends=db.queryForList("SELECT status FROM friendships WHERE user_one=? AND user_two=? FOR UPDATE",low,high);
    if(!friends.isEmpty() && !"Rejected".equals(friends.getFirst().get("status"))) throw bad("A friend request already exists or you are already friends.");
    db.update("INSERT INTO friendships(user_one,user_two,requester,status) VALUES(?,?,?,'Pending') ON DUPLICATE KEY UPDATE requester=VALUES(requester),status='Pending'",low,high,user);
    return Map.of("ok",true,"other_user",peer);
  }
  @PostMapping("/chats/{chatId}/request")
  @Transactional
  public Map<String,Object> respondMessageRequest(@RequestHeader("Authorization") String auth,@PathVariable long chatId,@RequestBody Map<String,Object> input) {
    long user=id(account(auth),"id"); var chat=chatFor(chatId,user);
    long low=id(chat,"user_one"),high=id(chat,"user_two");
    db.queryForList("SELECT id FROM accounts WHERE id IN (?,?) ORDER BY id FOR UPDATE",low,high);
    var rows=db.queryForList("SELECT * FROM message_requests WHERE user_one=? AND user_two=? FOR UPDATE",low,high);
    if(rows.isEmpty() || !"Pending".equals(rows.getFirst().get("status")) || id(rows.getFirst(),"sender")==user) throw bad("This message request is no longer awaiting your response.");
    String action=choice(input,"action",Set.of("Accept","Reject","Add friend"));
    db.update("UPDATE message_requests SET status=? WHERE user_one=? AND user_two=?",action.equals("Reject")?"Rejected":"Accepted",low,high);
    if(action.equals("Add friend")) {
      db.update("INSERT INTO friendships(user_one,user_two,requester,status) VALUES(?,?,?,'Pending') ON DUPLICATE KEY UPDATE requester=IF(status='Rejected',VALUES(requester),requester),status=IF(status='Rejected','Pending',status)",low,high,user);
    }
    return Map.of("ok",true);
  }
  @GetMapping("/friends")
  public List<Map<String,Object>> friends(@RequestHeader("Authorization") String auth) {
    long user=id(account(auth),"id");
    return db.queryForList("""
      SELECT a.id,a.name FROM friendships f JOIN accounts a ON a.id=IF(f.user_one=?,f.user_two,f.user_one)
      WHERE f.status='Accepted' AND (f.user_one=? OR f.user_two=?) AND a.deleted=FALSE
      ORDER BY a.name,a.id
      """,user,user,user);
  }
  @GetMapping("/friend-requests")
  public List<Map<String,Object>> friendRequests(@RequestHeader("Authorization") String auth) {
    long user=id(account(auth),"id");
    return db.queryForList("SELECT f.user_one,f.user_two,f.requester,a.name FROM friendships f JOIN accounts a ON a.id=f.requester WHERE f.status='Pending' AND f.requester<>? AND (f.user_one=? OR f.user_two=?) ORDER BY f.requester",user,user,user);
  }
  @PostMapping("/friend-requests/{requester}/decision")
  @Transactional
  public Map<String,Object> decideFriendRequest(@RequestHeader("Authorization") String auth,@PathVariable long requester,@RequestBody Map<String,Object> input) {
    long user=id(account(auth),"id"),low=Math.min(user,requester),high=Math.max(user,requester);
    String decision=choice(input,"decision",Set.of("Accept","Reject"));
    if(db.update("UPDATE friendships SET status=? WHERE user_one=? AND user_two=? AND requester=? AND status='Pending'",decision.equals("Accept")?"Accepted":"Rejected",low,high,requester)!=1) throw bad("Friend request not found.");
    return Map.of("ok",true);
  }

  @GetMapping("/chats/{chatId}/messages")
  @Transactional
  public List<Map<String,Object>> messages(@RequestHeader("Authorization") String auth,@PathVariable long chatId) {
    long user=id(account(auth),"id"); chatFor(chatId,user);
    db.update("UPDATE chat_messages SET is_read=TRUE WHERE chat_id=? AND sender<>?",chatId,user);
    return db.queryForList("SELECT id,sender,text,image,created_at, sender=? AS mine FROM chat_messages WHERE chat_id=? ORDER BY id",user,chatId);
  }
  @PostMapping("/chats/{chatId}/messages")
  @Transactional
  public Map<String,Object> sendMessage(@RequestHeader("Authorization") String auth,@PathVariable long chatId,@RequestBody Map<String,Object> input) {
    long user=id(account(auth),"id"); var chat=chatFor(chatId,user);
    String text=Objects.toString(input.get("text"),"").trim(); if(text.length()>2000) throw bad("Message is too long.");
    String image=exchangeImage(input,false); if(text.isEmpty() && image==null) throw bad("Enter a message or add a photo.");
    long peer=id(chat,"user_one")==user?id(chat,"user_two"):id(chat,"user_one");
    if(db.queryForList("SELECT id FROM accounts WHERE id=? AND deleted=FALSE AND suspended=FALSE",peer).isEmpty()) throw bad("This user is unavailable.");
    long low=id(chat,"user_one"),high=id(chat,"user_two");
    db.queryForList("SELECT id FROM accounts WHERE id IN (?,?) ORDER BY id FOR UPDATE",low,high);
    var requests=db.queryForList("SELECT * FROM message_requests WHERE user_one=? AND user_two=? FOR UPDATE",low,high);
    if(requests.isEmpty()) {
      boolean alreadyFriends=!db.queryForList("SELECT 1 FROM friendships WHERE user_one=? AND user_two=? AND status='Accepted'",low,high).isEmpty();
      db.update("INSERT INTO message_requests(user_one,user_two,sender,status) VALUES(?,?,?,?)",low,high,user,alreadyFriends?"Accepted":"Pending");
    } else if (!"Accepted".equals(requests.getFirst().get("status"))) {
      throw bad("Wait for the other user to accept the message request before sending more messages.");
    }
    db.update("INSERT INTO chat_messages(chat_id,sender,text,image) VALUES(?,?,?,?)",chatId,user,text,image);
    return Map.of("ok",true);
  }

  @GetMapping("/admin/exchanges")
  public List<Map<String, Object>> adminExchanges(@RequestHeader("Authorization") String auth) {
    requireAdmin(account(auth));
    return db.queryForList("""
        SELECT e.id,e.title,e.description,e.image,e.owner,e.recipient,e.removed,e.removed_by,e.waiting,e.cancelled,
          owner.name AS owner_name,owner.email AS owner_email,
          recipient.name AS recipient_name,
          EXISTS(SELECT 1 FROM exchange_items used WHERE used.contribution=e.id) AS has_exchanged,
          EXISTS(SELECT 1 FROM exchange_matches em WHERE em.status='Pending' AND (em.item_one=e.id OR em.item_two=e.id)) AS awaiting_confirmation
          ,EXISTS(SELECT 1 FROM exchange_matches em WHERE em.status='Finished' AND (em.item_one=e.id OR em.item_two=e.id)) AS finished
        FROM exchange_items e JOIN accounts owner ON owner.id=e.owner
        LEFT JOIN accounts recipient ON recipient.id=e.recipient ORDER BY e.id DESC
        """);
  }

  private String exchangeDescription(Map<String, Object> input) {
    Object raw = input.get("description");
    if (raw != null && !(raw instanceof String)) throw bad("Enter a valid description.");
    String description = raw == null ? "" : ((String) raw).trim();
    if (description.length() > 2000) throw bad("Description must be at most 2000 characters.");
    return description;
  }

  private String exchangeImage(Map<String, Object> input, boolean requiredImage) {
    Object raw = input.get("image");
    if (raw == null || (raw instanceof String text && text.isBlank())) {
      if (requiredImage) throw bad("Choose an image for the exchange item.");
      return null;
    }
    if (!(raw instanceof String image) || image.length() > 2_800_000 ||
        !image.matches("data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+")) {
      throw bad("Choose a JPEG, PNG or WebP image smaller than 2 MB.");
    }
    return (String) raw;
  }

  private boolean exchangeRemoved(Object value) {
    return Boolean.TRUE.equals(value) || (value instanceof Number n && n.intValue() != 0);
  }

  private Map<String,Object> exchangeForAdminUpdate(long exchangeId) {
    var rows = db.queryForList("SELECT * FROM exchange_items WHERE id=? FOR UPDATE", exchangeId);
    if (rows.isEmpty()) throw bad("Exchange item not found.");
    var item = rows.getFirst();
    var uses = db.queryForList("SELECT id FROM exchange_items WHERE contribution=? FOR UPDATE", exchangeId);
    if (item.get("recipient") != null || !uses.isEmpty() || exchangeRemoved(item.get("waiting"))) {
      throw bad("This item is part of a match and cannot be edited or removed.");
    }
    return item;
  }

  @PostMapping("/admin/exchanges/{exchangeId}/cancel")
  @Transactional
  public Map<String,Object> adminCancelExchange(@RequestHeader("Authorization") String auth, @PathVariable long exchangeId, @RequestBody Map<String,Object> input) {
    var administrator=account(auth);
    requireAdmin(administrator);
    String reason=required(input,"reason",200);
    db.queryForList("SELECT id FROM exchange_items ORDER BY id FOR UPDATE");
    var rows = db.queryForList("SELECT * FROM exchange_items WHERE id=? AND removed=FALSE",exchangeId);
    if (rows.isEmpty()) throw bad("Exchange item not found.");
    var item=rows.getFirst();
    if (exchangeRemoved(item.get("cancelled"))) throw bad("This exchange was already cancelled.");
    if (!db.queryForList("SELECT id FROM exchange_matches WHERE status='Finished' AND (item_one=? OR item_two=?)",exchangeId,exchangeId).isEmpty()) throw bad("This exchange has already finished and cannot be cancelled.");
    if (item.get("recipient") == null) {
      if (!exchangeRemoved(item.get("waiting"))) throw bad("This item is not waiting for a match.");
      db.update("UPDATE exchange_items SET waiting=FALSE WHERE id=?",exchangeId);
      long action=recordExchangeModeration(item,administrator,"Stopped",reason);
      notifyExchangeAction(id(item,"owner"),action,item,"stopped",reason);
      return Map.of("ok",true);
    }
    db.update("UPDATE exchange_matches SET status='Cancelled' WHERE status IN ('Pending','Confirmed') AND (item_one=? OR item_two=?)",exchangeId,exchangeId);
    db.update("UPDATE exchange_items SET cancelled=TRUE,waiting=FALSE WHERE id=?",exchangeId);
    if (item.get("contribution") != null) {
      long other=id(item,"contribution");
      db.update("UPDATE exchange_items SET cancelled=TRUE,waiting=FALSE WHERE id=? AND contribution=?",other,exchangeId);
    }
    var recipients=new HashSet<Long>(); recipients.add(id(item,"owner")); recipients.add(id(item,"recipient"));
    long action=recordExchangeModeration(item,administrator,"Cancelled",reason);
    for (long user : recipients) notifyExchangeAction(user,action,item,"cancelled",reason);
    return Map.of("ok",true);
  }

  @DeleteMapping("/admin/exchanges/{exchangeId}")
  @Transactional
  public Map<String,Object> adminRemoveExchange(@RequestHeader("Authorization") String auth, @PathVariable long exchangeId, @RequestBody Map<String,Object> input) {
    var admin=account(auth); requireAdmin(admin);
    String reason=required(input,"reason",200);
    var item=exchangeForAdminUpdate(exchangeId);
    if (exchangeRemoved(item.get("removed"))) throw bad("This item is already removed.");
    db.update("UPDATE exchange_items SET removed=TRUE,removed_by='Admin' WHERE id=?",exchangeId);
    long action=recordExchangeModeration(item,admin,"Removed",reason);
    notifyExchangeAction(id(item,"owner"),action,item,"removed",reason);
    return Map.of("ok",true);
  }

  @PostMapping("/admin/exchanges/{exchangeId}/restore")
  @Transactional
  public Map<String,Object> adminRestoreExchange(@RequestHeader("Authorization") String auth, @PathVariable long exchangeId, @RequestBody Map<String,Object> input) {
    var admin=account(auth); requireAdmin(admin);
    String reason=required(input,"reason",200);
    var item = exchangeForAdminUpdate(exchangeId);
    if (!exchangeRemoved(item.get("removed"))) throw bad("This item is not removed.");
    if (!"Admin".equals(item.get("removed_by"))) throw bad("Only exchange items removed by an administrator can be restored by an administrator.");
    db.update("UPDATE exchange_items SET removed=FALSE,removed_by=NULL WHERE id=?",exchangeId);
    long action=recordExchangeModeration(item,admin,"Restored",reason);
    notifyExchangeAction(id(item,"owner"),action,item,"restored",reason);
    return Map.of("ok",true);
  }

  private long recordExchangeModeration(Map<String,Object> item,Map<String,Object> admin,String action,String reason) {
    db.update("INSERT INTO exchange_moderation_actions(exchange_item_id,administrator_id,action,reason) VALUES(?,?,?,?)",id(item,"id"),id(admin,"id"),action,reason);
    return db.queryForObject("SELECT LAST_INSERT_ID()",Long.class);
  }
  private void notifyExchangeAction(long recipient,long action,Map<String,Object> item,String verb,String reason) {
    String title=Objects.toString(item.get("title"));
    if (title.codePointCount(0,title.length())>40) title=title.substring(0,title.offsetByCodePoints(0,40))+"…";
    String message="Exchange item “"+title+"” was "+verb+". Reason: "+reason;
    db.update("INSERT INTO notifications(recipient,exchange_action_id,message) VALUES(?,?,?)",recipient,action,message);
  }

  @PostMapping("/admin/users")
  @Transactional
  public Map<String, Object> adminCreateUser(@RequestHeader("Authorization") String auth,
      @RequestBody Map<String, Object> input) {
    requireAdmin(account(auth));
    String email=email(input), password=required(input,"password",128), name=required(input,"name",100);
    if (!email.matches("[a-z0-9.!#$%&'*+/=?^_`{|}~-]+@" + java.util.regex.Pattern.quote(domain))) throw bad("Use your @"+domain+" institutional email.");
    if(password.length()<8) throw bad("Use at least 8 characters for your password.");
    try {
      db.update("INSERT INTO accounts(name,email,password_hash) VALUES(?,?,?)",name,email,hash(password));
    } catch(DuplicateKeyException ex) { throw bad("This email is already registered."); }
    return Map.of("email",email);
  }

  @PutMapping("/admin/users/{id}")
  @Transactional
  public Map<String, Object> adminUpdateUser(@RequestHeader("Authorization") String auth,
      @PathVariable long id, @RequestBody Map<String, Object> input) {
    requireAdmin(account(auth));
    throw forbidden("Administrators cannot change a student's username or campus email.");
  }

  @GetMapping("/admin/profile")
  public Map<String, Object> adminProfile(@RequestHeader("Authorization") String auth) {
    var administrator = account(auth);
    requireAdmin(administrator);
    return db.queryForMap("SELECT id,name,email,role,profile_image,created_at,last_login_at FROM accounts WHERE id=?", id(administrator, "id"));
  }

  @PutMapping("/admin/profile")
  @Transactional
  public Map<String, Object> updateAdminProfile(@RequestHeader("Authorization") String auth, @RequestBody Map<String, Object> input) {
    var actor=account(auth);
    requireAdmin(actor);
    long userId=id(actor,"id");
    var user=db.queryForMap("SELECT password_hash FROM accounts WHERE id=? FOR UPDATE",userId);
    String name=required(input,"name",120);
    String image=input.containsKey("image") ? exchangeImage(input,false) : null;
    String next=Objects.toString(input.get("newPassword"),"");
    if (!next.isEmpty()) {
      String current=required(input,"currentPassword",128);
      if (next.length()<12 || next.length()>128) throw bad("Use 12 to 128 characters for your new password.");
      if (!matches(current,(String)user.get("password_hash"))) throw bad("Current password is incorrect.");
      if (matches(next,(String)user.get("password_hash"))) throw bad("Choose a different password.");
    }
    if (input.containsKey("image")) db.update("UPDATE accounts SET name=?,profile_image=? WHERE id=?",name,image,userId);
    else db.update("UPDATE accounts SET name=? WHERE id=?",name,userId);
    if (!next.isEmpty()) {
      db.update("UPDATE accounts SET password_hash=? WHERE id=?",hash(next),userId);
      db.update("DELETE FROM sessions WHERE account_id=? AND token<>?",userId,tokenHash(bearer(auth)));
    }
    return Map.of("ok",true);
  }

  @GetMapping("/admin/users")
  public List<Map<String, Object>> users(@RequestHeader("Authorization") String auth) {
    requireAdmin(account(auth));
    return db.queryForList("SELECT id,name,email,verified,suspended,role,created_at,last_login_at FROM accounts WHERE deleted=FALSE ORDER BY id DESC");
  }

  @PostMapping("/admin/users/{id}/verify")
  @Transactional
  public Map<String, Object> adminVerifyUser(@RequestHeader("Authorization") String auth, @PathVariable long id) {
    requireAdmin(account(auth));
    var rows = db.queryForList("SELECT id FROM accounts WHERE id=? AND role='STUDENT' AND deleted=FALSE FOR UPDATE", id);
    if (rows.isEmpty()) throw bad("Student account not found.");
    db.update("UPDATE accounts SET verified=TRUE,code_hash=NULL,code_until=NULL WHERE id=?", id);
    return Map.of("ok", true);
  }

  @PostMapping("/admin/users/{id}")
  @Transactional
  public Map<String, Object> suspend(@RequestHeader("Authorization") String auth, @PathVariable long id,
      @RequestBody Map<String, Object> input) {
    var administrator = account(auth);
    requireAdmin(administrator);
    if (!(input.get("suspended") instanceof Boolean state)) throw bad("Specify the account status.");
    var users=db.queryForList("SELECT id,email,suspended FROM accounts WHERE id=? AND role='STUDENT' AND deleted=FALSE FOR UPDATE",id);
    if (users.isEmpty()) throw bad("Student account not found.");
    var user=users.getFirst();
    if (state && Boolean.TRUE.equals(user.get("suspended"))) throw bad("This account is already suspended.");
    String reason = state ? required(input,"reason",200) : null;
    if (state) {
      Integer requests=db.queryForObject("SELECT COUNT(*) FROM purchase_requests r JOIN listings l ON l.id=r.listing_id WHERE (r.buyer=? OR l.seller=?) AND r.status IN ('Pending','Approved')",Integer.class,id,id);
      Integer exchanges=db.queryForObject("""
          SELECT COUNT(*) FROM exchange_items e WHERE e.removed=FALSE AND e.cancelled=FALSE AND (e.owner=? OR e.recipient=?)
          AND (e.waiting=TRUE OR (e.recipient IS NOT NULL AND NOT EXISTS
            (SELECT 1 FROM exchange_matches m WHERE m.status='Finished' AND (m.item_one=e.id OR m.item_two=e.id))))
          """,Integer.class,id,id);
      if ((requests != null && requests > 0) || (exchanges != null && exchanges > 0))
        throw bad("Stop this student's active transactions and exchanges first. The other users will be notified of the reason.");
    }
    if (db.update("UPDATE accounts SET suspended=? WHERE id=? AND role='STUDENT' AND deleted=FALSE",state,id) == 0) throw bad("Student account not found.");
    if (state) {
      db.update("DELETE FROM sessions WHERE account_id=?",id);
      db.update("INSERT INTO account_suspension_actions(account_id,administrator_id,reason) VALUES(?,?,?)",id,id(administrator,"id"),reason);
      sendSuspensionEmail((String)user.get("email"),reason);
    }
    return Map.of("ok",true);
  }

  private Map<String, Object> account(String auth) {
    var rows = db.queryForList("""
        SELECT a.id,a.role FROM accounts a JOIN sessions s ON a.id=s.account_id
        WHERE s.token=? AND s.expires_at>NOW() AND a.verified=TRUE AND a.suspended=FALSE AND a.deleted=FALSE
        """,tokenHash(bearer(auth)));
    if (rows.isEmpty()) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED,"Sign in to continue.");
    return rows.getFirst();
  }

  private Map<String, Object> listingForUpdate(long listingId) {
    var rows = db.queryForList("SELECT * FROM listings WHERE id=? FOR UPDATE", listingId);
    if (rows.isEmpty()) throw bad("Listing not found.");
    return rows.getFirst();
  }

  private static String bearer(String auth) {
    return auth.startsWith("Bearer ") ? auth.substring(7) : "";
  }

  private static void requireAdmin(Map<String, Object> user) {
    if (!"ADMIN".equals(user.get("role"))) throw forbidden("Administrator access required.");
  }

  private static void requireStudent(Map<String, Object> user) {
    if (!"STUDENT".equals(user.get("role"))) throw forbidden("Only the buyer or seller can perform this action.");
  }

  private static String email(Map<String, Object> input) {
    return required(input,"email",254).toLowerCase(Locale.ROOT);
  }

  private static String required(Map<String, Object> input, String key, int limit) {
    if (!(input.get(key) instanceof String value) || value.isBlank() || value.length() > limit) {
      throw bad("Enter a valid " + key + ".");
    }
    return key.toLowerCase(Locale.ROOT).endsWith("password") ? value : value.strip();
  }

  private static String choice(Map<String, Object> input, String key, Set<String> allowed) {
    String value = required(input,key,40);
    if (!allowed.contains(value)) throw bad("Select a valid " + key + ".");
    return value;
  }

  private static long id(Map<String, Object> row, String key) {
    if (row.get(key) instanceof Number number) return number.longValue();
    throw bad("Invalid identifier.");
  }

  private static BigDecimal money(Map<String, Object> input, String key) {
    try {
      BigDecimal amount = new BigDecimal(Objects.toString(input.get(key),"")).setScale(2,RoundingMode.UNNECESSARY);
      if (amount.signum() > 0 && amount.compareTo(new BigDecimal("99999999.99")) <= 0) return amount;
    } catch (NumberFormatException | ArithmeticException ignored) { }
    throw bad("Enter a positive price with up to two decimal places.");
  }

  private static String randomHex(int size) {
    byte[] bytes = new byte[size];
    RANDOM.nextBytes(bytes);
    return HexFormat.of().formatHex(bytes);
  }

  private static String tokenHash(String token) {
    try {
      return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(token.getBytes(StandardCharsets.UTF_8)));
    } catch (Exception ex) { throw new IllegalStateException(ex); }
  }

  private static String hash(String password) {
    String salt = randomHex(16);
    return salt + ":" + derive(password,salt);
  }

  private static boolean matches(String password, String encoded) {
    String[] parts = encoded.split(":");
    return MessageDigest.isEqual(derive(password,parts[0]).getBytes(StandardCharsets.UTF_8),parts[1].getBytes(StandardCharsets.UTF_8));
  }

  private static String derive(String password, String salt) {
    var spec = new PBEKeySpec(password.toCharArray(),HexFormat.of().parseHex(salt),210_000,256);
    try {
      return HexFormat.of().formatHex(SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).getEncoded());
    } catch (Exception ex) { throw new IllegalStateException(ex); }
    finally { spec.clearPassword(); }
  }

  private void sendSupportReply(String email, long ticketId, String reply) {
    try {
      String body="Reply to your Donut support request #"+ticketId+":\n\n"+reply;
      if (!outbox.isBlank()) {
        Path dir=Files.createDirectories(Path.of(outbox));
        Files.writeString(dir.resolve("support-reply-"+ticketId+".txt"),email+"\n"+body+"\n");
        return;
      }
      if (mailFrom.isBlank()) throw new IllegalStateException();
      JavaMailSender sender=mailSender.getIfAvailable();
      if (sender==null) throw new IllegalStateException();
      SimpleMailMessage message=new SimpleMailMessage();
      message.setFrom(mailFrom); message.setTo(email);
      message.setSubject("Donut support request #"+ticketId); message.setText(body);
      sender.send(message);
    } catch (Exception ex) { throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Could not send the reply. The request remains open."); }
  }

  private void sendSuspensionEmail(String email, String reason) {
    try {
      String body="Your Donut account has been suspended.\n\nReason: " + reason + "\n\nTo ask for help, open the Donut app and choose Contact Admin on the sign-in screen. You can submit a request without signing in.";
      if (!outbox.isBlank()) {
        Path dir=Files.createDirectories(Path.of(outbox));
        Files.writeString(dir.resolve("suspension-" + tokenHash(email) + ".txt"), email + "\n" + body + "\n");
        return;
      }
      if (mailFrom.isBlank()) throw new IllegalStateException();
      JavaMailSender sender=mailSender.getIfAvailable();
      if (sender==null) throw new IllegalStateException();
      SimpleMailMessage message=new SimpleMailMessage();
      message.setFrom(mailFrom);
      message.setTo(email);
      message.setSubject("Your Donut account has been suspended");
      message.setText(body);
      sender.send(message);
    } catch (Exception ex) {
      throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Could not send the suspension email. The account was not suspended.");
    }
  }

  private void sendCode(String email, String code) {
    try {
      if (!outbox.isBlank()) {
        Path dir = Files.createDirectories(Path.of(outbox));
        Files.writeString(dir.resolve(tokenHash(email) + ".txt"),email + "\n" + code + "\n");
        return;
      }
      if (mailFrom.isBlank()) throw new IllegalStateException();
      JavaMailSender sender = mailSender.getIfAvailable();
      if (sender == null) throw new IllegalStateException();
      SimpleMailMessage message = new SimpleMailMessage();
      message.setFrom(mailFrom);
      message.setTo(email);
      message.setSubject("Donut verification code");
      message.setText("Your Donut verification code is " + code + ". It expires in 10 minutes.");
      sender.send(message);
    } catch (Exception ex) {
      throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,"Verification delivery is unavailable.");
    }
  }

  private static ResponseStatusException bad(String message) { return new ResponseStatusException(HttpStatus.BAD_REQUEST,message); }
  private static ResponseStatusException forbidden(String message) { return new ResponseStatusException(HttpStatus.FORBIDDEN,message); }
}
