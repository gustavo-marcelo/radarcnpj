package ia.espalha.cnpj.usuario;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

@Component
public class AdminSeeder implements ApplicationRunner {

	private static final Logger log = LoggerFactory.getLogger(AdminSeeder.class);

	private final UsuarioRepository repository;
	private final PasswordEncoder passwordEncoder;
	private final String email;
	private final String senha;

	public AdminSeeder(UsuarioRepository repository, PasswordEncoder passwordEncoder,
			@Value("${app.admin.email}") String email, @Value("${app.admin.senha}") String senha) {
		this.repository = repository;
		this.passwordEncoder = passwordEncoder;
		this.email = email.toLowerCase();
		this.senha = senha;
	}

	@Override
	public void run(ApplicationArguments args) {
		var adminOpt = repository.findByEmail(email);
		String senhaHash = passwordEncoder.encode(senha);

		if (adminOpt.isPresent()) {
			Usuario admin = adminOpt.get();
			if (!passwordEncoder.matches(senha, admin.senhaHash())) {
				repository.updateSenha(admin.id(), senhaHash);
				log.info("Senha do usuário ADMIN atualizada: {}", email);
			} else {
				log.debug("Usuário ADMIN já existe com senha correta: {}", email);
			}
			// Garante que está ativo e com papel ADMIN
			if (!admin.ativo() || !admin.isAdmin()) {
				repository.update(new Usuario(
						admin.id(), admin.nome(), admin.email(), admin.senhaHash(),
						"ADMIN", true, admin.criadoEm(), admin.atualizadoEm()));
				log.info("Usuário ADMIN corrigido (ativo/papel): {}", email);
			}
			return;
		}

		repository.insert(new Usuario(
				null, "Administrador", email,
				senhaHash, "ADMIN", true, null, null));
		log.info("Usuário ADMIN inicial criado: {}", email);
	}
}