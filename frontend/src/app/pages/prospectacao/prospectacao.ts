import { ChangeDetectionStrategy, Component, inject, signal } from '@angular/core';
import { FormsModule } from '@angular/forms';
import { RouterLink } from '@angular/router';
import { firstValueFrom } from 'rxjs';

import { ApiService } from '../../core/services/api.service';

interface ClientePotencial {
  cnpjBasico: string;
  cnpjOrdem: string;
  cnpjDv: string;
  cnpjCompleto: string;
  razaoSocial: string;
  nomeFantasia: string;
  uf: string;
  municipio: string;
  ddd1: string;
  telefone1: string;
  correioEletronico: string;
  porte: string;
  capitalSocial: number;
  identificadorMatrizFilial: string;
  cnaeFiscalSecundaria: string;
  dataInicioAtividade: string;
  naturezaJuridica: string;
  score: number;
}

const UFS = [
  'SC', 'RS', 'PR', 'SP', 'DF',
];

@Component({
  selector: 'app-prospectacao',
  imports: [FormsModule, RouterLink],
  templateUrl: './prospectacao.html',
  changeDetection: ChangeDetectionStrategy.OnPush,
})
export class Prospectacao {
  private readonly api = inject(ApiService);

  ufs = 'SC,RS,PR,SP,DF';
  cnae = '';
  scoreMinimo: number | null = null;
  limite = 200;

  carregando = signal(false);
  erro = signal('');
  clientes = signal<ClientePotencial[]>([]);
  mostrarAjuda = signal(false);

  alternarAjuda(): void {
    this.mostrarAjuda.set(!this.mostrarAjuda());
  }

  fecharAjuda(): void {
    this.mostrarAjuda.set(false);
  }

  telefone(c: ClientePotencial): string {
    if (!c.ddd1 && !c.telefone1) {
      return '—';
    }
    return `(${c.ddd1 ?? ''}) ${c.telefone1 ?? ''}`;
  }

  async buscar(): Promise<void> {
    this.carregando.set(true);
    this.erro.set('');
    const params = new URLSearchParams();
    params.set('ufs', this.ufs);
    if (this.cnae.trim()) {
      params.set('cnae', this.cnae.trim());
    }
    if (this.scoreMinimo != null && this.scoreMinimo > 0) {
      params.set('scoreMinimo', String(this.scoreMinimo));
    }
    params.set('limite', String(this.limite));

    try {
      const resposta = await firstValueFrom(
        this.api.get<ClientePotencial[]>(`/estabelecimentos/clientes-potenciais?${params}`),
      );
      this.clientes.set(resposta);
    } catch (e) {
      this.clientes.set([]);
      this.erro.set(
        (e as { error?: { detail?: string } })?.error?.detail ??
          'Erro ao buscar clientes potenciais.',
      );
    } finally {
      this.carregando.set(false);
    }
  }

  async exportar(): Promise<void> {
    if (this.carregando()) {
      return;
    }
    this.carregando.set(true);
    this.erro.set('');
    const params = new URLSearchParams();
    params.set('ufs', this.ufs);
    if (this.cnae.trim()) {
      params.set('cnae', this.cnae.trim());
    }
    if (this.scoreMinimo != null && this.scoreMinimo > 0) {
      params.set('scoreMinimo', String(this.scoreMinimo));
    }
    params.set('limite', String(this.limite));

    try {
      const blob = await firstValueFrom(
        this.api.blob(`/exportacao/clientes-potenciais?${params}`),
      );
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = 'prospectacao-clientes.xlsx';
      document.body.appendChild(a);
      a.click();
      document.body.removeChild(a);
      URL.revokeObjectURL(url);
    } catch (e) {
      this.erro.set(
        (e as { error?: { detail?: string } })?.error?.detail ??
          'Erro ao exportar prospecção.',
      );
    } finally {
      this.carregando.set(false);
    }
  }
}
